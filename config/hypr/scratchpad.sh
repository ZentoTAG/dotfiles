#!/usr/bin/env bash

# A small wrapper around the special workspace. It inspects Hyprland's live
# client list and waits for the configured terminal to map before toggling it.
set -u

workspace="special:scratchpad"
class="term-scratchpad"

has_scratchpad() {
    hyprctl clients -j 2>/dev/null \
        | jq -e --arg workspace "$workspace" --arg class "$class" \
            'any(.[]; (.class == $class or .class == "kitty-scratchpad") and .workspace.name == $workspace)' \
        >/dev/null
}

toggle_workspace() {
    hyprctl eval 'hl.dispatch(hl.dsp.workspace.toggle_special("scratchpad"))' \
        >/dev/null 2>&1
}

if has_scratchpad; then
    toggle_workspace
    exit 0
fi

"$HOME/.config/hypr/term" --class "$class" --title scratchpad --directory "$HOME" \
    >/dev/null 2>&1 &

# The terminal needs a moment to create its Wayland surface and the window rule needs
# to move it to the special workspace. Do not start another Kitty meanwhile.
for _ in $(seq 1 50); do
    if has_scratchpad; then
        toggle_workspace
        exit 0
    fi
    sleep 0.1
done

exit 1
