#!/usr/bin/env bash
set -euo pipefail

BIN="$HOME/.local/bin"
PICTURES="$(xdg-user-dir PICTURES 2>/dev/null || true)"
[[ -n "$PICTURES" && "$PICTURES" != "$HOME" ]] || PICTURES="$HOME/Изображения"
DIR="$PICTURES/Screenshots"
mkdir -p "$DIR"

OUT="$DIR/shot_$(date '+%Y-%m-%d_%H-%M-%S').png"

# Сначала локальные копии (если есть), затем пакеты grim/slurp/wl-clipboard из PATH.
resolve() {
  local name="$1"
  if [[ -x "$BIN/$name" ]]; then
    printf '%s' "$BIN/$name"
  else
    command -v "$name" 2>/dev/null || true
  fi
}

SLURP="$(resolve slurp)"
GRIM="$(resolve grim)"
WLCOPY="$(resolve wl-copy)"
if [[ -z "$SLURP" || -z "$GRIM" || -z "$WLCOPY" ]]; then
  echo "Нужны grim, slurp и wl-clipboard (packages/official.txt)" >&2
  exit 1
fi

GEOM="$("$SLURP")" || exit 0
[[ -n "$GEOM" ]] || exit 0

"$GRIM" -g "$GEOM" - | tee "$OUT" | "$WLCOPY" -t image/png
