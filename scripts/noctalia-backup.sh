#!/usr/bin/env bash
# Backup ALL Noctalia configuration into a single self-contained archive.
# Usage: noctalia-backup.sh [output-dir]
set -euo pipefail

OUT_DIR="${1:-$HOME/data/archives/noctalia}"
CONFIG_DIR="$HOME/.config"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/noctalia"
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/noctalia"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/noctalia"
WALLPAPER_DIR="$HOME/data/wallpapers"
MPV_WALLPAPER_DIR="$HOME/data/media/wallpapers"
ICON_THEME_DIR="$HOME/.local/share/icons/Noctalia-Folders"
SYSTEMD_USER_DIR="$CONFIG_DIR/systemd/user"
STAMP="$(date +%Y-%m-%d_%H%M%S)"
NAME="noctalia-backup-$STAMP"
ARCHIVE="$OUT_DIR/$NAME.tar.zst"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
ROOT="$TMP/$NAME"
mkdir -p "$ROOT"

echo "Собираю бэкап Noctalia..."

# 1. Settings + state (~/.local/state/noctalia) — sockets/pid excluded
if [[ -d "$STATE_DIR" ]]; then
    echo "  Состояние и настройки: $STATE_DIR"
    mkdir -p "$ROOT/files/.local/state"
    rsync -a \
        --exclude '*.sock' --exclude '*.pid' --exclude '*.lock' \
        "$STATE_DIR" "$ROOT/files/.local/state/"
    # Socket-файлы (srw-------) rsync может не отфильтровать по имени — чистим отдельно
    find "$ROOT/files/.local/state/noctalia" -type s -delete
else
    echo "  ⚠️  $STATE_DIR не найден — пропускаю"
fi

# 2. Ручные конфиги/хуки Noctalia (~/.config/noctalia)
if [[ -d "$CONFIG_DIR/noctalia" ]]; then
    echo "  Хуки и палитры: $CONFIG_DIR/noctalia"
    mkdir -p "$ROOT/files/.config"
    rsync -a \
        --exclude '__pycache__/' --exclude '*.pyc' \
        "$CONFIG_DIR/noctalia" "$ROOT/files/.config/"
fi

# 3. Сгенерированные темы и файлы шаблонов
GENERATED=(
    ".config/btop/themes/noctalia.theme"
    ".config/fastfetch/themes/noctalia.jsonc"
    ".config/fastfetch/config.jsonc"
    ".config/gtk-3.0/noctalia.css"
    ".config/gtk-3.0/noctalia-extensions.css"
    ".config/gtk-3.0/noctalia-extensions"
    ".config/gtk-4.0/noctalia.css"
    ".config/gtk-4.0/noctalia-extensions.css"
    ".config/hypr/noctalia.lua"
    ".config/luciole/colors.toml"
    ".config/luciole/settings.toml"
    ".config/opencode/themes/matugen.json"
    ".config/qt5ct/colors/noctalia.conf"
    ".config/qt6ct/colors/noctalia.conf"
    ".config/telegram-desktop/themes/noctalia.tdesktop-theme"
    ".config/tmux/themes/noctalia.conf"
    ".config/tmux/tmux.conf"
    ".config/vesktop/themes"
    ".config/kitty/themes/noctalia.conf"
    ".config/foot/themes"
    ".config/niri/noctalia.kdl"
)
for rel in "${GENERATED[@]}"; do
    src="$HOME/$rel"
    if [[ -e "$src" ]]; then
        mkdir -p "$ROOT/files/$(dirname "$rel")"
        rsync -a "$src" "$ROOT/files/$(dirname "$rel")/"
    fi
done

# 4. Иконки папок, генерируемые из акцента
if [[ -d "$ICON_THEME_DIR" ]]; then
    echo "  Иконки папок: $ICON_THEME_DIR"
    mkdir -p "$ROOT/files/.local/share/icons"
    rsync -a "$ICON_THEME_DIR" "$ROOT/files/.local/share/icons/"
fi

# 5. Пользовательские юниты systemd (только noctalia-*)
for unit in "$SYSTEMD_USER_DIR"/noctalia-*; do
    [[ -e "$unit" ]] || continue
    mkdir -p "$ROOT/files/.config/systemd/user"
    cp -a "$unit" "$ROOT/files/.config/systemd/user/"
done
if [[ -d "$SYSTEMD_USER_DIR/default.target.wants" ]]; then
    for link in "$SYSTEMD_USER_DIR/default.target.wants"/noctalia-*; do
        [[ -L "$link" ]] || continue
        mkdir -p "$ROOT/files/.config/systemd/user/default.target.wants"
        cp -a "$link" "$ROOT/files/.config/systemd/user/default.target.wants/"
    done
fi

# 6. Обои, на которые ссылаются настройки/плеер (чтобы картинка совпала 1:1)
echo "  Обои..."
mapfile -t WALLPAPERS < <(
    python3 - "$HOME" <<'PY'
import os, re, sys
home = sys.argv[1]
files = []
for p in [
    os.path.join(home, ".local/state/noctalia/settings.toml"),
    os.path.join(home, ".local/state/noctalia/mpvpaper/assignments.json"),
]:
    try:
        text = open(p, encoding="utf-8").read()
    except OSError:
        continue
    for m in re.findall(r'"(/[^"]+)"', text):
        if os.path.isfile(m) and m not in files:
            files.append(m)
for f in files:
    print(f)
PY
)
for wp in "${WALLPAPERS[@]}"; do
    for base in "$WALLPAPER_DIR" "$MPV_WALLPAPER_DIR"; do
        if [[ "$wp" == "$base/"* && -f "$wp" ]]; then
            rel="${wp#$HOME/}"
            dup="${wp#"$base"/}"
            if [[ ! -e "$ROOT/files/$rel" ]]; then
                mkdir -p "$ROOT/files/$(dirname "$rel")"
                cp -a "$wp" "$ROOT/files/$rel"
                printf '%s\t%s\n' "$rel" "$dup" >>"$ROOT/wallpapers.tsv"
                echo "    + ${wp#"$HOME"/}"
            fi
        fi
    done
done

# 7. Аватар кэша (если есть)
if [[ -f "$CACHE_DIR/avatar.png" ]]; then
    mkdir -p "$ROOT/files/.cache/noctalia"
    cp -a "$CACHE_DIR/avatar.png" "$ROOT/files/.cache/noctalia/"
fi

# 8. Метаданные архива
{
    echo "created=$(date -Iseconds)"
    echo "source_home=$HOME"
    echo "hostname=$(hostname)"
    echo "noctalia_version=$(noctalia --version 2>/dev/null | head -n 1 || true)"
    echo "git_commit=$(git -C "$HOME/data/dotfiles" rev-parse HEAD 2>/dev/null || true)"
    echo "git_dirty=$(git -C "$HOME/data/dotfiles" status --porcelain 2>/dev/null | wc -l)"
} >"$ROOT/manifest.txt"

# 9. Конфиг от самого Noctalia (валидируемый слепок настроек)
if command -v noctalia >/dev/null 2>&1; then
    noctalia config export full --credentials omit >"$ROOT/noctalia-export.toml" 2>/dev/null || true
fi

mkdir -p "$OUT_DIR"
echo "  Сжимаю в $ARCHIVE..."
tar -C "$TMP" -I 'zstd -19 -T0 -q' -cf "$ARCHIVE" "$NAME"
chmod 600 "$ARCHIVE"
ln -sfn "$NAME.tar.zst" "$OUT_DIR/latest.tar.zst"

SIZE="$(du -h "$ARCHIVE" | cut -f1)"
echo "Готово: $ARCHIVE ($SIZE)"
echo "Файлов в архиве: $(tar -I zstd -tf "$ARCHIVE" | wc -l)"
