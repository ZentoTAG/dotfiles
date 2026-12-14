function upscale --description "Апскейл изображений через Real-ESRGAN (ncnn-vulkan)"
    # Флаги (все необязательные, без них работает меню):
    #   -m/--mode 1..3   модель (см. меню)
    #   -w/--width N     после апскейла уменьшить до ширины N px, если больше
    #   -t/--tile N      размер тайла (0 = авто; 200..400 если не хватает VRAM)
    #   -g/--gpu N       номер Vulkan-устройства (по умолчанию авто)
    argparse 'm/mode=' 'w/width=' 't/tile=' 'g/gpu=' -- $argv
    or return 1

    # ------------------------------------------------------------------
    # Проверка зависимостей
    # ------------------------------------------------------------------
    set -l missing
    for dep in gum realesrgan-ncnn-vulkan magick
        if not command -q "$dep"
            set -a missing "$dep"
        end
    end
    if test (count $missing) -gt 0
        set_color red
        printf '❌ Не найдены: %s\n' (string join ', ' $missing)
        set_color normal
        printf 'gum и imagemagick: sudo pacman -S --needed gum imagemagick\n'
        printf 'realesrgan-ncnn-vulkan: AUR (paru -S realesrgan-ncnn-vulkan)\n'
        return 1
    end

    if test (count $argv) -eq 0
        printf 'Использование: upscale [-m 1..3] [-w ширина] [-t тайл] [-g gpu] <файл|папка>...\n'
        printf 'Примеры: upscale wall.jpg | upscale ~/data/media/wallpapers/\n'
        return 1
    end

    if set -q _flag_mode; and not contains -- "$_flag_mode" 1 2 3
        printf '❌ --mode должен быть 1, 2 или 3\n' >&2
        return 1
    end

    # Папка с моделями: пакеты кладут её в разные места
    set -l models_dir
    for d in /usr/share/realesrgan-ncnn-vulkan/models \
             /usr/share/realesrgan/models \
             /opt/realesrgan-ncnn-vulkan/models \
             $HOME/.local/share/realesrgan/models
        if test -d "$d"
            set models_dir "$d"
            break
        end
    end

    # ------------------------------------------------------------------
    # Сбор входных файлов
    # ------------------------------------------------------------------
    set -l sources
    set -l input_errors 0

    for arg in $argv
        if test -d "$arg"
            # Только верхний уровень папки; свои upscaled/ и optimized/ не трогаем
            set -l found (find -- "$arg" -maxdepth 1 -type f \( \
                -iname '*.jpg' -o -iname '*.jpeg' -o \
                -iname '*.png' -o -iname '*.webp' \) 2>/dev/null)
            if test (count $found) -eq 0
                set_color yellow
                printf '⚠️  Изображений не найдено: %s\n' "$arg"
                set_color normal
                set input_errors 1
                continue
            end
            for f in $found
                set -l abs (path resolve -- "$f")
                contains -- "$abs" $sources; or set -a sources "$abs"
            end
        else if test -f "$arg"
            set -l ext (string lower -- (path extension -- "$arg"))
            if not contains -- "$ext" .jpg .jpeg .png .webp
                set_color red
                printf '❌ Неподдерживаемый формат: %s\n' "$arg"
                set_color normal
                set input_errors 1
                continue
            end
            set -l abs (path resolve -- "$arg")
            contains -- "$abs" $sources; or set -a sources "$abs"
        else
            set_color red
            printf '❌ Файл не найден: %s\n' "$arg"
            set_color normal
            set input_errors 1
        end
    end

    if test (count $sources) -eq 0
        set_color red
        printf 'Нет изображений для обработки.\n'
        set_color normal
        return 1
    end
    set sources (path sort -- $sources)

    # ------------------------------------------------------------------
    # Меню: модель
    # ------------------------------------------------------------------
    printf '\n'
    set_color brblue
    printf 'Найдено изображений: %s\n' (count $sources)
    set_color normal

    set -l choices \
        "1. Аниме ×2 (быстро, для 1080p → 4K)" \
        "2. Аниме ×4 (лучшее качество для артов)" \
        "3. Универсальная ×4 (фото и арты с текстурами)"

    set -l mode
    if set -q _flag_mode
        set mode "$_flag_mode"
    else
        set -l choice (gum choose --header "Какую модель использовать?" \
            --cursor "▶ " $choices)
        if test $status -ne 0; or test -z "$choice"
            printf '\nОтменено.\n'
            return 130
        end
        set mode (string sub -l 1 -- "$choice")
    end

    # Модель и её родной масштаб. x4plus-модели умеют только ×4,
    # поэтому ×2 делает только animevideov3.
    set -l model
    set -l native
    switch "$mode"
        case 1
            set model realesr-animevideov3
            set native 2
        case 2
            set model realesrgan-x4plus-anime
            set native 4
        case 3
            set model realesrgan-x4plus
            set native 4
    end

    # ------------------------------------------------------------------
    # Меню: итоговая ширина
    # ------------------------------------------------------------------
    set -l max_width 0
    if set -q _flag_width
        set max_width "$_flag_width"
    else if not set -q _flag_mode
        set -l wchoice (gum choose --header "Итоговый размер?" --cursor "▶ " \
            "Как есть (после апскейла)" \
            "Не шире 3840 px (4K)" \
            "Не шире 2560 px (1440p)")
        if test $status -ne 0; or test -z "$wchoice"
            printf '\nОтменено.\n'
            return 130
        end
        switch "$wchoice"
            case '*3840*'
                set max_width 3840
            case '*2560*'
                set max_width 2560
        end
    end

    set -l tile 0
    set -q _flag_tile; and set tile "$_flag_tile"

    printf '\n'
    set_color --bold
    printf 'Модель: %s (×%s)' "$model" "$native"
    if test "$max_width" -gt 0
        printf ', потолок ширины: %s px' "$max_width"
    end
    printf '\n'
    set_color normal

    # ------------------------------------------------------------------
    # Обработка
    # ------------------------------------------------------------------
    set -l ok_count 0
    set -l fail_count 0
    set -l total_before 0
    set -l total_after 0

    for src in $sources
        set -l base (path basename -- "$src")
        set -l stem (path change-extension '' -- "$base")
        set -l before (stat -c %s -- "$src" 2>/dev/null)
        set -l dim_before (magick identify -format '%wx%h' -- "$src[0]" 2>/dev/null)

        set -l outdir (path dirname -- "$src")"/upscaled"
        set -l target "$outdir/$stem-x$native.png"

        if not mkdir -p -- "$outdir" 2>/dev/null
            set_color red
            printf '❌ Не удалось создать папку: %s\n' "$outdir"
            set_color normal
            set fail_count (math "$fail_count + 1")
            continue
        end

        # Результат пишем во временный файл: упавший запуск не затрёт старый
        set -l tmp (mktemp --suffix=.png "$outdir/.upscale.XXXXXX" 2>/dev/null)
        if test -z "$tmp"
            set_color red
            printf '❌ Не удалось создать временный файл в: %s\n' "$outdir"
            set_color normal
            set fail_count (math "$fail_count + 1")
            continue
        end

        printf '  • %s (%s) ... ' "$base" "$dim_before"

        set -l cmd realesrgan-ncnn-vulkan -i "$src" -o "$tmp" \
            -n "$model" -s "$native" -f png -t "$tile"
        test -n "$models_dir"; and set -a cmd -m "$models_dir"
        set -q _flag_gpu; and set -a cmd -g "$_flag_gpu"

        set -l cmd_output ($cmd 2>&1)
        set -l cmd_status $status

        set -l success 0
        if test $cmd_status -eq 0; and test -s "$tmp"
            # Даунскейл после апскейла: Lanczos, только если шире потолка
            if test "$max_width" -gt 0
                magick "$tmp" -filter Lanczos -resize "$max_width"'x>' "$tmp" 2>/dev/null
            end
            if mv -f -- "$tmp" "$target" 2>/dev/null
                set success 1
            end
        end
        rm -f -- "$tmp"

        if test "$success" -eq 1
            set -l after (stat -c %s -- "$target" 2>/dev/null)
            set -l dim_after (magick identify -format '%wx%h' -- "$target" 2>/dev/null)
            set total_before (math "$total_before + $before")
            set total_after (math "$total_after + $after")
            set ok_count (math "$ok_count + 1")
            set_color green
            printf '✓ %s, %.2f МБ\n' "$dim_after" (math "$after / 1048576")
            set_color normal
        else
            set fail_count (math "$fail_count + 1")
            set_color red
            printf '✗\n'
            set_color normal
            set -l n (count $cmd_output)
            set -l from 1
            test $n -gt 4; and set from (math "$n - 3")
            for line in $cmd_output[$from..$n]
                printf '      %s\n' "$line"
            end
            if string match -q '*vkAllocateMemory*' -- "$cmd_output"; or string match -q '*out of memory*' -- "$cmd_output"
                printf '      Похоже, не хватило VRAM: попробуй -t 200\n'
            end
        end
    end

    # ------------------------------------------------------------------
    # Сводка
    # ------------------------------------------------------------------
    printf '\n'
    if test "$ok_count" -gt 0
        printf '  Готово: %s файл(ов), %.2f МБ → %.2f МБ (PNG)\n' "$ok_count" \
            (math "$total_before / 1048576") (math "$total_after / 1048576")
    end
    if test "$fail_count" -gt 0
        set_color red
        printf '  Ошибок: %s\n' "$fail_count"
        set_color normal
    end
    set_color brblack
    printf '  Результаты: папка upscaled/ рядом с исходными файлами.\n'
    printf '  Дальше в WebP: imgc --mode 3 <папка>/upscaled\n'
    set_color normal

    if test "$fail_count" -gt 0; or test "$input_errors" -gt 0
        return 1
    end
    return 0
end
