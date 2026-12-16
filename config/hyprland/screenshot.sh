#!/usr/bin/env bash
# Freeze the screen, let the user select an area, then pass the capture on.
#   screenshot.sh edit  -> open in swappy
#   screenshot.sh ocr   -> run tesseract, copy text to clipboard
#   screenshot.sh ask   -> choose via notification buttons, or keys while it is
#                          shown (submap "screenshot" in extra.conf):
#                          e/Return = edit, o = ocr, c/Escape = copy.
#                          Dismissed/timed out (8s) -> copy image to clipboard.
#   screenshot.sh choose edit|ocr|copy
#                       -> answer the pending "ask" prompt (used by the submap;
#                          noctalia v5 has no IPC to press a notification button)
# The capture happens while the screen is still frozen; wayfreeze is killed
# before the (slow) follow-up step so the screen unfreezes immediately.

mode="${1:-edit}"
prompt="${XDG_RUNTIME_DIR:-/tmp}/screenshot-prompt" # notification id, then the answer

if [ "$mode" = choose ]; then
  id="$(head -n1 "$prompt" 2>/dev/null)"
  [ -n "$id" ] || exit 0
  echo "$2" >> "$prompt"
  # closing the notification makes the waiting notify-send return
  exec busctl --user call org.freedesktop.Notifications /org/freedesktop/Notifications \
    org.freedesktop.Notifications CloseNotification u "$id"
fi

img="$(mktemp --suffix=.png)"
trap 'rm -f "$img"' EXIT

wayfreeze --after-freeze-cmd "grim -g \"\$(slurp)\" '$img'; pkill -x wayfreeze"

# slurp cancelled (Escape) -> nothing captured
[ -s "$img" ] || exit 0

if [ "$mode" = ask ]; then
  # always leave the submap, even if this script dies, else e/o stay grabbed
  trap 'hyprctl -q dispatch submap reset; rm -f "$img" "$prompt"' EXIT
  hyprctl -q dispatch submap screenshot
  # explicit timeout: noctalia never expires notifications that have actions
  # -p prints the id first (stdbuf: right away, not at exit); a clicked button or
  # "choose" appends the answer
  : > "$prompt"
  stdbuf -oL notify-send -p -t 8000 -a screenshot -i "$img" -A "edit=(E)dit" -A "ocr=(O)CR" -A "copy=(C)opy" Screenshot >> "$prompt"
  mode="$(sed -n 2p "$prompt")"
  hyprctl -q dispatch submap reset
fi

case "$mode" in
  edit) swappy -f "$img" ;;
  ocr) tesseract "$img" - | wl-copy ;;
  *) wl-copy < "$img" ;;
esac
