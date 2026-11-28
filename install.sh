#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
B4_VERSION="${B4_VERSION:-v1.93.0}"
HOSTS_BEGIN="# >>> hyprcfg custom hosts >>>"
HOSTS_END="# <<< hyprcfg custom hosts <<<"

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
mkdir -p "$HOME/.config" "$HOME/.local/bin"
cp -a "$REPO_DIR/configs/.config/." "$HOME/.config/"
cp -a "$REPO_DIR/configs/home/." "$HOME/"

say "Кастомные записи /etc/hosts"
if [[ -f "$REPO_DIR/system/hosts" ]]; then
  hosts_tmp="$(mktemp)"
  awk -v begin="$HOSTS_BEGIN" -v end="$HOSTS_END" '
    NR == FNR {
      if ($0 !~ /^[[:space:]]*$/ && $0 !~ /^[[:space:]]*#/) custom[$0] = 1
      next
    }
    $0 == begin { skip = 1; next }
    $0 == end   { skip = 0; next }
    !skip && !($0 in custom) { print }
  ' "$REPO_DIR/system/hosts" /etc/hosts > "$hosts_tmp"
  {
    cat "$hosts_tmp"
    printf '\n%s\n' "$HOSTS_BEGIN"
    cat "$REPO_DIR/system/hosts"
    printf '%s\n' "$HOSTS_END"
  } | sudo tee /etc/hosts >/dev/null
  rm -f "$hosts_tmp"
fi

say "Плагины Noctalia"
echo "Источники и включённые плагины: ~/.local/state/noctalia/settings.toml"
echo "Noctalia подтянет их git-источники при следующем запуске."

say "Пользовательские сервисы"
if command -v systemctl >/dev/null 2>&1; then
  if systemctl --user daemon-reload 2>/dev/null; then
    systemctl --user enable --now vault-volume-lock.service 2>/dev/null ||
      echo "Не удалось включить vault-volume-lock.service" >&2
    systemctl --user enable --now discord-openh264.timer 2>/dev/null ||
      echo "Не удалось включить discord-openh264.timer" >&2
  else
    echo "Нет user-сессии systemd — включи сервисы вручную после входа." >&2
  fi
fi

say "Discord: фикс OpenH264"
if command -v systemctl >/dev/null 2>&1; then
  systemctl --user enable --now hyprcfg-discord-fix.timer 2>/dev/null ||
    echo "Не удалось включить hyprcfg-discord-fix.timer" >&2
fi
if [[ -x "$HOME/.local/bin/hyprcfg-discord-fix" ]]; then
  "$HOME/.local/bin/hyprcfg-discord-fix" ||
    echo "Не удалось поставить фикс OpenH264" >&2
fi
echo "Источники фикса: https://github.com/h4ze404/discord_openh264_fix"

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
