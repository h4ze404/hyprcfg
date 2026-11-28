#!/usr/bin/env bash
set -euo pipefail

BIN="$HOME/.local/bin"
PICTURES="$(xdg-user-dir PICTURES 2>/dev/null || true)"
[[ -n "$PICTURES" && "$PICTURES" != "$HOME" ]] || PICTURES="$HOME/Изображения"
DIR="$PICTURES/Screenshots"
mkdir -p "$DIR"

OUT="$DIR/shot_$(date '+%Y-%m-%d_%H-%M-%S').png"

GEOM="$("$BIN/slurp")" || exit 0
[[ -n "$GEOM" ]] || exit 0

"$BIN/grim" -g "$GEOM" - | tee "$OUT" | "$BIN/wl-copy" -t image/png
