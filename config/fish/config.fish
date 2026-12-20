source /usr/share/cachyos-fish-config/cachyos-config.fish

function fish_greeting
end

cd $HOME
# ============================================
# АВТОЗАПУСК HYPRLAND ОТКЛЮЧЁН
# ============================================
# Запуском DE/WM теперь управляет Noctalia Greeter.
# Этот блок нельзя выполнять для niri-session и других сессий:
# login Fish запускается внутри выбранной Wayland-сессии и иначе
# заменял любой выбор на Hyprland.
# if status is-login && test -z "$WAYLAND_DISPLAY" && test (tty) = /dev/tty1
#     sleep 2
#     exec start-hyprland
# end

source ~/.config/fish/functions/copy.fish

# ============================================
# ПЕРЕОПРЕДЕЛЕНИЕ СИСТЕМНОГО ALIAS cleanup
# ============================================
# /usr/share/cachyos-fish-config/cachyos-config.fish (строка 117) создаёт
#   alias cleanup='sudo pacman -Rns (pacman -Qtdq)'
# который перекрывает нашу функцию cleanup. Удаляем алиас и загружаем функцию.
functions -e cleanup 2>/dev/null

function ls --wraps eza --description 'ls via eza, compact grid'
    eza --icons --group-directories-first $argv
end
function la --wraps eza --description 'ls with hidden files'
    eza -a --icons --group-directories-first $argv
end
function ll --wraps eza --description 'long listing'
    eza -l --icons --group-directories-first --git $argv
end

source ~/.config/fish/functions/cleanup.fish
zoxide init fish | source
test -f ~/.secrets.fish; and source ~/.secrets.fish
