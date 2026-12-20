#!/usr/bin/env bash

# A small wrapper around the special workspace. It inspects Hyprland's live
# client list and waits for Kitty to be mapped before toggling the workspace.
set -u

workspace="special:scratchpad"
class="kitty-scratchpad"

has_scratchpad() {
    hyprctl clients -j 2>/dev/null \
        | jq -e --arg workspace "$workspace" --arg class "$class" \
            'any(.[]; .class == $class and .workspace.name == $workspace)' \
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

kitty --class "$class" --title scratchpad --directory "$HOME" \
    >/dev/null 2>&1 &

# Kitty needs a moment to create its Wayland surface and the window rule needs
# to move it to the special workspace. Do not start another Kitty meanwhile.
for _ in $(seq 1 50); do
    if has_scratchpad; then
        toggle_workspace
        exit 0
    fi
    sleep 0.1
done

exit 1
