#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
B4_VERSION="${B4_VERSION:-v1.93.0}"

say() {
  printf '\n==> %s\n' "$*"
}

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Запусти скрипт обычным пользователем, не root." >&2
  exit 1
fi

sudo -v

read_pkgs() {
  grep -vE '^[[:space:]]*(#|$)' "$1" || true
}

say "Установка yay"
if ! command -v yay >/dev/null 2>&1; then
  sudo pacman -S --needed --noconfirm base-devel git
  yay_tmp="$(mktemp -d)"
  git clone --depth 1 https://aur.archlinux.org/yay.git "$yay_tmp/yay"
  (
    cd "$yay_tmp/yay"
    makepkg -si --noconfirm
  )
  rm -rf "$yay_tmp"
else
  echo "yay уже установлен"
fi

say "Установка пакетов"
mapfile -t OFFICIAL_PKGS < <(read_pkgs "$REPO_DIR/packages/official.txt")
mapfile -t AUR_PKGS < <(read_pkgs "$REPO_DIR/packages/aur.txt")
if (( ${#OFFICIAL_PKGS[@]} )); then
  yay -S --needed --noconfirm "${OFFICIAL_PKGS[@]}"
fi
if (( ${#AUR_PKGS[@]} )); then
  yay -S --needed --noconfirm "${AUR_PKGS[@]}"
fi

say "Копирование конфигов"
mkdir -p "$HOME/.config"
cp -a "$REPO_DIR/configs/.config/." "$HOME/.config/"
cp -a "$REPO_DIR/configs/home/." "$HOME/"

say "Установка b4 ${B4_VERSION}"
curl -fsSL https://raw.githubusercontent.com/DanielLavrushin/b4/main/install.sh |
  sudo sh -s -- --quiet "$B4_VERSION"

say "Восстановление конфига b4"
if command -v systemctl >/dev/null 2>&1; then
  sudo systemctl stop b4 2>/dev/null || true
fi
sudo mkdir -p /etc/b4
sudo install -m 600 "$REPO_DIR/b4/b4.json" /etc/b4/b4.json
if command -v systemctl >/dev/null 2>&1; then
  sudo systemctl enable --now b4
else
  sudo /etc/init.d/b4 restart 2>/dev/null || true
fi

say "Готово"
echo "Web UI b4: http://127.0.0.1:7000"
