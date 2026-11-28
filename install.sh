#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
B4_VERSION="${B4_VERSION:-v1.93.0}"
LY_TTY="${LY_TTY:-tty2}"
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

say "Репозиторий CachyOS"
CACHY_MIRRORLIST="/etc/pacman.d/cachyos-mirrorlist"
if ! grep -Eq '^[[:space:]]*\[cachyos\][[:space:]]*$' /etc/pacman.conf; then
  {
    printf '\n[cachyos]\n'
    printf 'Include = %s\n' "$CACHY_MIRRORLIST"
  } | sudo tee -a /etc/pacman.conf >/dev/null
fi
if [[ ! -s "$CACHY_MIRRORLIST" ]]; then
  curl -fsSL https://raw.githubusercontent.com/CachyOS/CachyOS-PKGBUILDS/master/cachyos-mirrorlist/cachyos-mirrorlist |
    sudo tee "$CACHY_MIRRORLIST" >/dev/null
fi
if ! pacman-key --list-keys 2>/dev/null | grep -q 'CachyOS <admin@cachyos.org>'; then
  curl -fsSL https://raw.githubusercontent.com/CachyOS/CachyOS-PKGBUILDS/master/cachyos-keyring/cachyos.gpg |
    sudo pacman-key --add - >/dev/null
  sudo pacman-key --lsign-key 882DCFE48E2051D48E2562ABF3B607488DB35A47 >/dev/null
fi
sudo pacman -Sy

# linux-cachyos-headers требует pahole>=1:1.32-2, а в extra может лежать старый
# 1:1.32-1. Ставим/обновляем pahole из CachyOS до основной транзакции пакетов.
if pacman -Si cachyos/pahole >/dev/null 2>&1; then
  sudo pacman -S --needed --noconfirm cachyos/pahole
else
  echo "В репозитории cachyos нет pahole — проверь зеркало, иначе linux-cachyos-headers не встанет" >&2
fi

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

say "Ly и uwsm"
for pkg in ly uwsm; do
  if ! pacman -Q "$pkg" >/dev/null 2>&1; then
    yay -S --needed --noconfirm "$pkg"
  fi
done
if command -v systemctl >/dev/null 2>&1; then
  sudo systemctl enable --now "ly@${LY_TTY}.service" 2>/dev/null ||
    echo "Не удалось включить ly@${LY_TTY}.service" >&2
fi
echo "Ly будет появляться на ${LY_TTY}; сессия hyprland-uwsm доступна в списке."

say "Определение видеокарты"
gpu="unknown"
for vendor_file in /sys/class/drm/card*/device/vendor; do
  [[ -r "$vendor_file" ]] || continue
  case "$(< "$vendor_file")" in
    0x10de|10de) gpu="nvidia" ;;
    0x1002|1002) [[ $gpu == unknown ]] && gpu="amd" ;;
  esac
done
if [[ $gpu == unknown ]] && command -v lspci >/dev/null 2>&1; then
  if lspci | grep -qi 'NVIDIA'; then
    gpu="nvidia"
  elif lspci | grep -qiE 'AMD|ATI|Radeon'; then
    gpu="amd"
  fi
fi
echo "Видеокарта: $gpu"

set_mkinitcpio_modules() {
  local conf=/etc/mkinitcpio.conf
  if grep -q '^MODULES=' "$conf"; then
    sudo sed -i -E "s|^MODULES=.*|MODULES=($1)|" "$conf"
  else
    printf '\nMODULES=(%s)\n' "$1" | sudo tee -a "$conf" >/dev/null
  fi
}

set_kernel_param() {
  local key="$1" value="${2-}" kv="" file=/etc/kernel/cmdline
  if [[ ! -f "$file" ]]; then
    echo "Нет $file — проверь конфигурацию загрузчика вручную." >&2
    return 0
  fi
  [[ -n "$value" ]] && kv="$key=$value"
  awk -v key="$key" -v kv="$kv" '
    {
      out = ""
      for (i = 1; i <= NF; i++) {
        if (index($i, key "=") == 1) continue
        out = out (out ? " " : "") $i
      }
      if (kv != "") out = out (out ? " " : "") kv
      print out
    }
  ' "$file" | sudo tee "$file" >/dev/null
}

GPU_PKGS=()
case "$gpu" in
  nvidia)
    GPU_PKGS=(nvidia-open-dkms nvidia-utils lib32-nvidia-utils nvidia-settings linux-firmware-nvidia)
    ;;
  amd)
    GPU_PKGS=(mesa lib32-mesa vulkan-radeon lib32-vulkan-radeon linux-firmware-radeon)
    ;;
esac
if (( ${#GPU_PKGS[@]} )); then
  say "Драйвер для $gpu"
  yay -S --needed --noconfirm "${GPU_PKGS[@]}"
fi

if [[ $gpu == nvidia ]]; then
  say "NVIDIA: модули и modeset"
  set_mkinitcpio_modules "nvidia nvidia_modeset nvidia_uvm nvidia_drm"
  set_kernel_param nvidia_drm.modeset 1
  echo "Кеш шейдеров: 8 GiB через ~/.config/environment.d/99-nvidia-shader-cache.conf"
  echo "Другой размер: NVIDIA_SHADER_CACHE_SIZE=<байты> ./install.sh"
elif [[ $gpu == amd ]]; then
  say "AMD: убираем nvidia-модули"
  set_mkinitcpio_modules ""
  set_kernel_param nvidia_drm.modeset ""
else
  echo "Не удалось определить GPU — MODULES и cmdline не трогаются." >&2
fi

if [[ $gpu == nvidia || $gpu == amd ]]; then
  say "Пересборка initramfs"
  sudo mkinitcpio -P
fi

say "Копирование конфигов"
mkdir -p "$HOME/.config" "$HOME/.local/bin"
cp -a "$REPO_DIR/configs/.config/." "$HOME/.config/"
cp -a "$REPO_DIR/configs/home/." "$HOME/"

# Конфиги хранят путь original-пользователя — подменяем на текущий $HOME.
while IFS= read -r -d '' cfg; do
  sed -i "s|/home/h4ze404|$HOME|g" "$cfg"
done < <(grep -IrlZ '/home/h4ze404' \
  "$HOME/.config" "$HOME/.local/bin" "$HOME/.local/state" \
  "$HOME/.bashrc" "$HOME/.profile" 2>/dev/null || true)

if [[ $gpu == nvidia && -n "${NVIDIA_SHADER_CACHE_SIZE:-}" ]]; then
  mkdir -p "$HOME/.config/environment.d"
  printf '__GL_SHADER_DISK_CACHE=1\n__GL_SHADER_DISK_CACHE_SIZE=%s\n' \
    "$NVIDIA_SHADER_CACHE_SIZE" > "$HOME/.config/environment.d/99-nvidia-shader-cache.conf"
fi

# GitHub Web UI загружает файлы без executable-бита — выставляем его сами.
chmod +x \
  "$HOME/.local/bin/hidden-desktop.py" \
  "$HOME/.local/bin/hyprcfg-discord-fix" \
  "$HOME/.local/bin/screenshot.sh" \
  "$HOME/.local/bin/set-xcursor-xresources.sh" \
  "$HOME/.local/bin/vault-volume-lock"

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

say "Планировщик: scx_bpfland + игровой режим"
sudo install -Dm644 "$REPO_DIR/system/scx_loader.toml" /etc/scx_loader/config.toml
if command -v systemctl >/dev/null 2>&1; then
  sudo systemctl enable --now scx_loader.service 2>/dev/null ||
    echo "Не удалось включить scx_loader.service" >&2
fi
echo "Игровой режим переключается через gamemode."

say "Режим питания: performance"
if command -v systemctl >/dev/null 2>&1; then
  sudo systemctl enable --now power-profiles-daemon.service 2>/dev/null || true
fi
if command -v powerprofilesctl >/dev/null 2>&1; then
  powerprofilesctl set performance 2>/dev/null ||
    echo "Не удалось выставить performance — проверь power-profiles-daemon" >&2
fi

say "Пользовательские сервисы"
if command -v systemctl >/dev/null 2>&1; then
  if systemctl --user daemon-reload 2>/dev/null; then
    systemctl --user enable --now vault-volume-lock.service 2>/dev/null ||
      echo "Не удалось включить vault-volume-lock.service" >&2
    systemctl --user enable --now discord-openh264.timer 2>/dev/null ||
      echo "Не удалось включить discord-openh264.timer" >&2
    systemctl --user enable --now gamemoded.service 2>/dev/null ||
      echo "Не удалось включить gamemoded.service" >&2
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
# Конфиг кладём заранее: в --quiet установщик молча берёт отсюда URL geoip/geosite
# и качает базы из тех же источников, что прописаны в конфиге. Никаких вопросов.
sudo mkdir -p /etc/b4
sudo install -m 600 "$REPO_DIR/b4/b4.json" /etc/b4/b4.json
curl -fsSL https://raw.githubusercontent.com/DanielLavrushin/b4/main/install.sh |
  sudo sh -s -- --quiet "$B4_VERSION"

say "Восстановление конфига b4"
if command -v systemctl >/dev/null 2>&1; then
  sudo systemctl stop b4 2>/dev/null || true
fi
sudo install -m 600 "$REPO_DIR/b4/b4.json" /etc/b4/b4.json
if command -v systemctl >/dev/null 2>&1; then
  sudo systemctl enable --now b4
else
  sudo /etc/init.d/b4 restart 2>/dev/null || true
fi

say "Готово"
echo "Web UI b4: http://127.0.0.1:7000"
