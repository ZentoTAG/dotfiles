#!/usr/bin/env bash
# Restore ALL Noctalia configuration from an archive made by noctalia-backup.sh.
# Usage: noctalia-restore.sh <archive.tar.zst> [--no-apply] [--dry-run]
set -euo pipefail

ARCHIVE="${1:-}"
APPLY=1
DRY_RUN=0
for arg in "${@:2}"; do
    case "$arg" in
        --no-apply) APPLY=0 ;;
        --dry-run) DRY_RUN=1 ;;
        *) echo "Неизвестный аргумент: $arg" >&2; exit 2 ;;
    esac
done

if [[ -z "$ARCHIVE" ]]; then
    if [[ -e "$HOME/data/archives/noctalia/latest.tar.zst" ]]; then
        ARCHIVE="$HOME/data/archives/noctalia/latest.tar.zst"
    else
        echo "Использование: $0 <archive.tar.zst> [--no-apply] [--dry-run]" >&2
        exit 2
    fi
fi
if [[ ! -f "$ARCHIVE" ]]; then
    echo "Ошибка: архив не найден: $ARCHIVE" >&2
    exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
echo "Распаковываю $ARCHIVE..."
tar -C "$TMP" -I zstd -xf "$ARCHIVE"
ROOT="$(find "$TMP" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
[[ -n "$ROOT" && -d "$ROOT/files" ]] || { echo "Ошибка: странный архив (нет files/)" >&2; exit 1; }

SRC_HOME="$(grep '^source_home=' "$ROOT/manifest.txt" 2>/dev/null | cut -d= -f2- || true)"
SRC_HOME="${SRC_HOME:-$HOME}"
echo "Архив создан: $(grep '^created=' "$ROOT/manifest.txt" 2>/dev/null | cut -d= -f2- || echo 'неизвестно')"
echo "Старый HOME: $SRC_HOME — новый HOME: $HOME"

if [[ "$DRY_RUN" == 1 ]]; then
    echo "[dry-run] Будет восстановлено:"
    (cd "$ROOT/files" && find . -type f -o -type l | sort)
    exit 0
fi

# Проверка, что пакеты Noctalia установлены (не запускаем sudo сами)
if ! command -v noctalia >/dev/null 2>&1; then
    echo "⚠️  noctalia не установлен. Установите:"
    echo "    sudo pacman -S --needed noctalia noctalia-greeter greetd"
    echo "    (или ~/data/dotfiles/scripts/setup.sh), затем перезапустите скрипт."
    exit 1
fi

# Предупреждение о занятом shell: содержимое state лучше класть при остановленном Noctalia
if pgrep -x noctalia >/dev/null 2>&1; then
    echo "⚠️  Noctalia сейчас запущен. Чтобы настройки точно применились, лучше закрыть сессию"
    echo "    или выполнить после восстановления: noctalia msg config-reload"
fi

# 1. Копирование файлов поверх текущих
echo "Копирую файлы..."
rsync -a "$ROOT/files/" "$HOME/"

# 2. Перенос путей, если домашняя директория отличается
if [[ "$SRC_HOME" != "$HOME" ]]; then
    echo "Заменяю $SRC_HOME на $HOME в конфигах..."
    NEEDLES=(
        ".local/state/noctalia/settings.toml"
        ".local/state/noctalia/state.toml"
        ".local/state/noctalia/mpvpaper/assignments.json"
        ".config/noctalia/palettes"
        ".config/fastfetch/config.jsonc"
        ".config/opencode/opencode.json"
    )
    for rel in "${NEEDLES[@]}"; do
        target="$HOME/$rel"
        [[ -e "$target" ]] || continue
        if [[ -d "$target" ]]; then
            mapfile -t files < <(find "$target" -type f 2>/dev/null)
        else
            files=("$target")
        fi
        for f in "${files[@]}"; do
            grep -qF "$SRC_HOME" "$f" 2>/dev/null || continue
            python3 - "$f" "$SRC_HOME" "$HOME" <<'PY'
import sys
path, old, new = sys.argv[1:4]
try:
    data = open(path, "rb").read()
except OSError:
    sys.exit(0)
if old.encode() in data:
    open(path, "wb").write(data.replace(old.encode(), new.encode()))
PY
        done
    done
fi

# 3. Обои: если старых путей нет, пробуем найти такие же по имени в новых каталогах
if [[ -f "$ROOT/wallpapers.tsv" ]]; then
    while IFS=$'\t' read -r rel dup; do
        target="$HOME/$rel"
        if [[ ! -f "$target" ]]; then
            for cand in "$HOME/data/wallpapers/$dup" "$HOME/data/media/wallpapers/$dup"; do
                if [[ -f "$cand" ]]; then
                    mkdir -p "$(dirname "$target")"
                    cp -a "$cand" "$target"
                    echo "  Обои из нового места: $cand -> $target"
                    break
                fi
            done
        fi
    done <"$ROOT/wallpapers.tsv"
fi

# 4. Права на приватные файлы
chmod 600 "$HOME/.config/noctalia/palettes/"*.json 2>/dev/null || true
chmod 600 "$HOME/.local/state/noctalia/state.toml" 2>/dev/null || true
chmod 700 "$HOME/.local/state/noctalia/notification_history_assets" 2>/dev/null || true

# 5. Валидация настроек
if noctalia config validate "$HOME/.local/state/noctalia/settings.toml" >/dev/null 2>&1 \
    || (cd /tmp && noctalia config validate >/dev/null 2>&1); then
    echo "  settings.toml валиден ✓"
else
    echo "  ⚠️  noctalia config validate не прошёл — проверьте settings.toml"
fi

# 6. Пересборка сгенерированных тем и иконок
if [[ "$APPLY" == 1 ]]; then
    echo "Применяю темы и иконки..."
    if noctalia msg templates-apply >/dev/null 2>&1; then
        echo "  templates-apply ✓"
    else
        echo "  ⚠️  templates-apply не выполнился (Noctalia может быть не запущен)"
    fi
    if [[ -x "$HOME/data/dotfiles/scripts/noctalia-folder-icons" ]]; then
        "$HOME/data/dotfiles/scripts/noctalia-folder-icons" || true
    fi
    if command -v systemctl >/dev/null 2>&1; then
        # Юниты уже восстановлены из архива; перезагружаем и включаем path-watcher
        systemctl --user daemon-reload 2>/dev/null || true
        if [[ -e "$HOME/.config/systemd/user/noctalia-folder-icons.path" ]]; then
            systemctl --user enable --now noctalia-folder-icons.path 2>/dev/null || true
        fi
    fi
    if command -v noctalia >/dev/null 2>&1 && noctalia msg config-reload >/dev/null 2>&1; then
        echo "  config-reload ✓"
    fi
fi

# 7. Тема / обои в Greeter (синхронизация с shell)
if [[ "$APPLY" == 1 ]] && command -v noctalia >/dev/null 2>&1; then
    if noctalia msg greeter-sync >/dev/null 2>&1; then
        echo "  greeter-sync ✓"
    else
        echo "  ℹ️  greeter-sync не сработал (нужен запущенный shell или greeter-greeter)"
    fi
fi

echo "Готово!"
echo "Дальше: перелогиньтесь в сессию Noctalia (или перезагрузитесь), затем проверьте"
echo "  noctalia msg color-scheme-get"
echo "Плагины при необходимости обновите: noctalia msg plugins update"
