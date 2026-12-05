#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
B4_VERSION="${B4_VERSION:-v1.93.0}"
B4_INSTALL_URL="${B4_INSTALL_URL:-https://raw.githubusercontent.com/DanielLavrushin/b4/main/install.sh}"
LY_TTY="${LY_TTY:-tty2}"
HOSTS_BEGIN="# >>> hyprcfg custom hosts >>>"
HOSTS_END="# <<< hyprcfg custom hosts <<<"

say() {
  printf '\n==> %s\n' "$*"
}

warn() {
  printf '\n!! %s\n' "$*" >&2
}

ERRORS=()
fail() {
  warn "$*"
  ERRORS+=("$*")
}

# Выполняет команду, но не обрывает весь установщик: ошибка попадёт в итоговый список.
try() {
  if ! "$@"; then
    fail "Не выполнено: $*"
  fi
}

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Запусти скрипт обычным пользователем, не root." >&2
  exit 1
fi
if ! command -v sudo >/dev/null 2>&1; then
  echo "Не найден sudo. Сначала установи его от root: pacman -S --needed sudo" >&2
  exit 1
fi

LOG_FILE="${HYPRCFG_LOG:-$HOME/hyprcfg-install.log}"
if command -v tee >/dev/null 2>&1; then
  exec > >(tee -a "$LOG_FILE") 2>&1
fi
echo "Лог установки: $LOG_FILE"

sudo -v

if ! command -v curl >/dev/null 2>&1; then
  echo "Не найден curl — ставлю его до работы с репозиториями."
  if ! sudo pacman -S --needed --noconfirm curl; then
    echo "Не удалось установить curl — дальнейшая установка невозможна." >&2
    exit 1
  fi
fi

# Конфиги копируем в самом начале: даже если пакеты или драйверы упадут,
# dotfiles и настройки Umbriel уже будут на месте.
say "Копирование конфигов"
install_configs() {
  mkdir -p "$HOME/.config" "$HOME/.local/bin"
  cp -a "$REPO_DIR/configs/.config/." "$HOME/.config/" || return 1
  cp -a "$REPO_DIR/configs/home/." "$HOME/" || return 1

  # Конфиги хранят путь original-пользователя — подменяем на текущий $HOME.
  while IFS= read -r -d '' cfg; do
    sed -i "s|/home/h4ze404|$HOME|g" "$cfg"
  done < <(grep -IrlZ '/home/h4ze404' \
    "$HOME/.config" "$HOME/.local/bin" "$HOME/.local/state" \
    "$HOME/.bashrc" "$HOME/.profile" 2>/dev/null || true)

  # Обои при установке — из репозитория, копируются в ~/.local/share/wallpapers.
  # Перезаписываем path во всех секциях [wallpaper.*].
  local noctalia_settings="$HOME/.local/state/noctalia/settings.toml"
  local wallpaper_path="$HOME/.local/share/wallpapers/wallhaven-8373kj.png"
  if [[ -f "$noctalia_settings" ]]; then
    local settings_tmp
    settings_tmp="$(mktemp)"
    if awk -v wallpaper="$wallpaper_path" '
      /^\[/ { section = $0 }
      section ~ /^\[wallpaper/ && /^path = "/ {
        print "path = \"" wallpaper "\""
        next
      }
      { print }
    ' "$noctalia_settings" > "$settings_tmp" && [[ -s "$settings_tmp" ]]; then
      cat "$settings_tmp" > "$noctalia_settings"
    else
      rm -f "$settings_tmp"
      return 1
    fi
    rm -f "$settings_tmp"
  fi

  # GitHub Web UI загружает файлы без executable-бита — выставляем его сами.
  local script
  for script in \
    "$HOME/.local/bin/hyprcfg-discord-fix" \
    "$HOME/.local/bin/screenshot.sh" \
    "$HOME/.local/bin/set-xcursor-xresources.sh" \
    "$HOME/.local/bin/vault-volume-lock"; do
    if [[ -f "$script" ]]; then
      chmod +x "$script"
    fi
  done
}
try install_configs
if [[ ! -f "$HOME/.config/umbriel/config.toml" ]]; then
  fail "Конфиг Umbriel не скопирован: $HOME/.config/umbriel/config.toml"
fi

say "Репозиторий CachyOS"
CACHY_MIRRORLIST="/etc/pacman.d/cachyos-mirrorlist"
if ! grep -Eq '^[[:space:]]*\[cachyos\][[:space:]]*$' /etc/pacman.conf; then
  {
    printf '\n[cachyos]\n'
    printf 'Include = %s\n' "$CACHY_MIRRORLIST"
  } | sudo tee -a /etc/pacman.conf >/dev/null
fi
if [[ ! -s "$CACHY_MIRRORLIST" ]]; then
  if ! curl -fsSL https://raw.githubusercontent.com/CachyOS/CachyOS-PKGBUILDS/master/cachyos-mirrorlist/cachyos-mirrorlist |
    sudo tee "$CACHY_MIRRORLIST" >/dev/null; then
    fail "Не удалось скачать cachyos-mirrorlist"
  fi
fi
if ! pacman-key --list-keys 2>/dev/null | grep -q 'CachyOS <admin@cachyos.org>'; then
  if ! curl -fsSL https://raw.githubusercontent.com/CachyOS/CachyOS-PKGBUILDS/master/cachyos-keyring/cachyos.gpg |
    sudo pacman-key --add - >/dev/null; then
    fail "Не удалось импортировать ключ CachyOS"
  fi
  try sudo pacman-key --lsign-key 882DCFE48E2051D48E2562ABF3B607488DB35A47
fi
try sudo pacman -Syu --noconfirm

# Используем pacman из CachyOS (оптимизированная сборка).
try sudo pacman -S --needed --noconfirm cachyos/pacman

# Shelly — менеджер пакетов из CachyOS.
try sudo pacman -S --needed --noconfirm cachyos/shelly cachyos/shelly-flatpak-backend

# linux-cachyos-headers требует pahole>=1:1.32-2, а в extra может лежать старый
# 1:1.32-1. Ставим/обновляем pahole из CachyOS до основной транзакции пакетов.
if pacman -Si cachyos/pahole >/dev/null 2>&1; then
  try sudo pacman -S --needed --noconfirm cachyos/pahole
else
  warn "В репозитории cachyos нет pahole — проверь зеркало, иначе linux-cachyos-headers не встанет"
fi

read_pkgs() {
  grep -vE '^[[:space:]]*(#|$)' "$1" || true
}

say "Установка yay"
if ! command -v yay >/dev/null 2>&1; then
  # В CachyOS yay уже собран — сначала пробуем его, AUR-сборка только как запасной путь.
  if ! sudo pacman -S --needed --noconfirm yay; then
    try sudo pacman -S --needed --noconfirm base-devel git
    yay_tmp="$(mktemp -d)"
    if git clone --depth 1 https://aur.archlinux.org/yay.git "$yay_tmp/yay"; then
      if ! ( cd "$yay_tmp/yay" && makepkg -si --noconfirm ); then
        fail "yay не собрался — AUR-пакеты будут пропущены"
      fi
    else
      fail "Не удалось склонировать yay"
    fi
    rm -rf "$yay_tmp"
  fi
else
  echo "yay уже установлен"
fi

KERNEL_PKGS=(
  linux-cachyos linux-cachyos-headers
)

# Пакеты, которые нельзя ставить в общей транзакции.
# pahole уже поставлен из cachyos (см. выше). В extra лежит 1:1.32-1, и если
# передать pahole в общий pacman -S, он откатит пакет и сломает зависимость
# linux-cachyos-headers (pahole>=1:1.32-2). Поэтому исключаем его из списка.
BULK_SKIP_PKGS=(
  "${KERNEL_PKGS[@]}" pahole
)

say "Ядро и заголовки"
# Ставим отдельно от остальных пакетов: если ядро не встанет, остальное всё равно установится.
try sudo pacman -S --needed --noconfirm \
  linux-cachyos linux-cachyos-headers

# CachyOS — ядро по умолчанию: собираем UKI из linux-cachyos и ставим default'ным.
if pacman -Q linux-cachyos >/dev/null 2>&1; then
  cachy_preset=/etc/mkinitcpio.d/linux-cachyos.preset
  if [[ ! -f "$cachy_preset" ]] && [[ -f /usr/share/mkinitcpio/hook.preset ]]; then
    preset_tmp="$(mktemp)"
    sed 's|%PKGBASE%|linux-cachyos|g' /usr/share/mkinitcpio/hook.preset > "$preset_tmp"
    try sudo install -Dm644 "$preset_tmp" "$cachy_preset"
    rm -f "$preset_tmp"
  fi
  esp="/boot"
  if command -v bootctl >/dev/null 2>&1 && [[ -d /sys/firmware/efi ]]; then
    esp="$(sudo bootctl --print-esp-path 2>/dev/null || echo /boot)"
    [[ -n "$esp" ]] || esp=/boot
  fi
  try sudo sed -i -E "s|^#?default_uki=.*|default_uki=\"${esp}/EFI/Linux/arch-linux-cachyos.efi\"|" "$cachy_preset"
  try sudo mkinitcpio -p linux-cachyos
  if command -v bootctl >/dev/null 2>&1 && [[ -d /sys/firmware/efi ]]; then
    if sudo bash -c 'bootctl list | grep -q "arch-linux-cachyos"'; then
      try sudo bootctl set-default arch-linux-cachyos.efi
    fi
  fi
fi

say "Установка пакетов"
mapfile -t OFFICIAL_PKGS < <(read_pkgs "$REPO_DIR/packages/official.txt")
mapfile -t AUR_PKGS < <(read_pkgs "$REPO_DIR/packages/aur.txt")
REST_PKGS=()
for pkg in "${OFFICIAL_PKGS[@]}"; do
  skip=0
  for skip_pkg in "${BULK_SKIP_PKGS[@]}"; do
    [[ $pkg == "$skip_pkg" ]] && skip=1 && break
  done
  ((skip)) || REST_PKGS+=("$pkg")
done
if (( ${#REST_PKGS[@]} )); then
  # Официальные пакеты ставим напрямую pacman: меньше слоёв, чем yay.
  # Ядро, headers и pahole уже стоят отдельными транзакциями и сюда не попадают.
  try sudo pacman -S --needed --noconfirm "${REST_PKGS[@]}"
fi
if (( ${#AUR_PKGS[@]} )); then
  if command -v yay >/dev/null 2>&1; then
    try yay -S --needed --noconfirm "${AUR_PKGS[@]}"
  else
    fail "yay не установлен — AUR-пакеты пропущены: ${AUR_PKGS[*]}"
  fi
fi

say "Курсор Bibata-Modern-Ice"
# Пакет есть в репозитории CachyOS; ставим отдельно, чтобы курсор был даже
# если основной список пакетов отработал с ошибкой.
try sudo pacman -S --needed --noconfirm bibata-cursor-theme

say "Заголовки для установленных ядер"
# DKMS собирает модуль для каждого установленного ядра, которому есть headers.
mapfile -t KERNELS < <(pacman -Qq 2>/dev/null |
  grep -E '^linux(-lts|-zen|-hardened|-cachyos|-rt|-rt-lts)?$' || true)
for kernel in "${KERNELS[@]}"; do
  if pacman -Si "${kernel}-headers" >/dev/null 2>&1; then
    try sudo pacman -S --needed --noconfirm "${kernel}-headers"
  fi
done

say "Проверка ядра CachyOS"
if ! pacman -Q linux-cachyos >/dev/null 2>&1; then
  fail "linux-cachyos не установлен — пробую поставить отдельно"
  try sudo pacman -S --needed --noconfirm linux-cachyos linux-cachyos-headers
fi
if ! pacman -Q linux-cachyos-headers >/dev/null 2>&1; then
  fail "linux-cachyos-headers не установлен — DKMS не соберёт модули NVIDIA"
fi

say "Ly и uwsm"
for pkg in ly uwsm; do
  if ! pacman -Q "$pkg" >/dev/null 2>&1; then
    try sudo pacman -S --needed --noconfirm "$pkg"
  fi
done
if command -v systemctl >/dev/null 2>&1; then
  sudo systemctl enable --now "ly@${LY_TTY}.service" 2>/dev/null ||
    warn "Не удалось включить ly@${LY_TTY}.service"
fi
echo "Ly будет появляться на ${LY_TTY}; сессия umbriel доступна в списке."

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

read_mkinitcpio_modules() {
  local conf=/etc/mkinitcpio.conf line
  line="$(grep -m1 '^MODULES=' "$conf" 2>/dev/null || true)"
  line="${line#MODULES=(}"
  line="${line%)}"
  printf '%s' "$line"
}

write_mkinitcpio_modules() {
  local conf=/etc/mkinitcpio.conf
  if [[ ! -f "$conf" ]]; then
    fail "Не найден $conf"
    return 1
  fi
  if grep -q '^MODULES=' "$conf"; then
    sudo sed -i -E "s|^MODULES=.*|MODULES=($1)|" "$conf"
  else
    printf '\nMODULES=(%s)\n' "$1" | sudo tee -a "$conf" >/dev/null
  fi
}

# Добавляет модули, не затирая уже прописанные (encrypt, lvm2, свои модули и т.п.).
add_mkinitcpio_modules() {
  local current new mod
  current="$(read_mkinitcpio_modules)"
  new="$current"
  for mod in $1; do
    [[ " $new " == *" $mod "* ]] || new="${new:+$new }$mod"
  done
  write_mkinitcpio_modules "$new"
}

# Убирает только перечисленные модули, остальные оставляет на месте.
remove_mkinitcpio_modules() {
  local current new mod rm keep
  current="$(read_mkinitcpio_modules)"
  new=""
  for mod in $current; do
    keep=1
    for rm in $1; do
      [[ $mod == "$rm" ]] && keep=0
    done
    ((keep)) && new="${new:+$new }$mod"
  done
  write_mkinitcpio_modules "$new"
}

set_kernel_param() {
  local key="$1" value="${2-}" kv="" handled=0 tmp
  [[ -n "$value" ]] && kv="$key=$value"

  # systemd-boot / UKI. Пишем во временный файл: через tee тот же файл обрезается раньше чтения —
  # tee обрезает его раньше, чем awk успевает прочитать.
  if [[ -f /etc/kernel/cmdline ]]; then
    tmp="$(mktemp)"
    if awk -v key="$key" -v kv="$kv" '
      {
        out = ""
        for (i = 1; i <= NF; i++) {
          if (index($i, key "=") == 1) continue
          out = out (out ? " " : "") $i
        }
        if (kv != "") out = out (out ? " " : "") kv
        print out
      }
    ' /etc/kernel/cmdline > "$tmp" && sudo install -m 644 "$tmp" /etc/kernel/cmdline; then
      handled=1
    else
      fail "Не удалось обновить /etc/kernel/cmdline"
    fi
    rm -f "$tmp"
  fi

  # GRUB: убрать старый параметр и добавить новый в GRUB_CMDLINE_LINUX_DEFAULT.
  if [[ -f /etc/default/grub ]]; then
    tmp="$(mktemp)"
    if awk -v key="$key" -v kv="$kv" '
      function clean(s,   a, n, i, out) {
        n = split(s, a, " ")
        out = ""
        for (i = 1; i <= n; i++) {
          if (index(a[i], key "=") == 1) continue
          out = out (out ? " " : "") a[i]
        }
        return out
      }
      /^GRUB_CMDLINE_LINUX_DEFAULT=/ {
        line = $0
        sub(/^[^=]*="/, "", line)
        sub(/"$/, "", line)
        line = clean(line)
        if (kv != "") line = line (line ? " " : "") kv
        print "GRUB_CMDLINE_LINUX_DEFAULT=\"" line "\""
        next
      }
      /^GRUB_CMDLINE_LINUX=/ {
        line = $0
        sub(/^[^=]*="/, "", line)
        sub(/"$/, "", line)
        print "GRUB_CMDLINE_LINUX=\"" clean(line) "\""
        next
      }
      { print }
    ' /etc/default/grub > "$tmp" && sudo install -m 644 "$tmp" /etc/default/grub; then
      handled=1
    else
      fail "Не удалось обновить /etc/default/grub"
    fi
    rm -f "$tmp"
  fi

  if (( ! handled )); then
    warn "Нет /etc/kernel/cmdline и /etc/default/grub — проверь параметры ядра вручную."
  fi
}

# Старые версии установщика ошибочно дописывали в cmdline пакеты ядра:
# key=linux-cachyos ... и GRUB_CMDLINE_LINUX*=linux-cachyos ...
# Убираем этот мусор, если он остался с прошлых запусков.
clean_legacy_kernel_params() {
  local junk_re='(^|[[:space:]])(key|GRUB_CMDLINE_LINUX_DEFAULT|GRUB_CMDLINE_LINUX)=linux-cachyos'
  local files=() tmp
  [[ -f /etc/kernel/cmdline ]] && files+=(/etc/kernel/cmdline)
  [[ -f /etc/default/grub ]] && files+=(/etc/default/grub)
  (( ${#files[@]} )) || return 0
  grep -Eq "$junk_re" "${files[@]}" 2>/dev/null || return 0
  say "Чистка старых параметров ядра"
  if [[ -f /etc/default/grub ]]; then
    tmp="$(mktemp)"
    if awk '!/^[[:space:]]*(GRUB_CMDLINE_LINUX_DEFAULT|GRUB_CMDLINE_LINUX)="?linux-cachyos"?[[:space:]]*$/' \
      /etc/default/grub > "$tmp" && sudo install -m 644 "$tmp" /etc/default/grub; then
      :
    else
      fail "Не удалось очистить дубликаты в /etc/default/grub"
    fi
    rm -f "$tmp"
  fi
  set_kernel_param "key" ""
  set_kernel_param "GRUB_CMDLINE_LINUX_DEFAULT" ""
  set_kernel_param "GRUB_CMDLINE_LINUX" ""
}

GPU_PKGS=()
case "$gpu" in
  nvidia)
    GPU_PKGS=(nvidia-utils lib32-nvidia-utils nvidia-settings)
    ;;
  amd)
    GPU_PKGS=(mesa lib32-mesa vulkan-radeon lib32-vulkan-radeon linux-firmware-radeon)
    ;;
esac


if (( ${#GPU_PKGS[@]} )); then
  say "Драйвер для $gpu"
  try sudo pacman -S --needed --noconfirm "${GPU_PKGS[@]}"
fi
if [[ $gpu == nvidia ]]; then
  # DKMS-пакет ставим отдельно: если сборка модулей упадёт, userspace-драйвер уже будет.
  say "NVIDIA: nvidia-open-dkms"
  try sudo pacman -S --needed --noconfirm nvidia-open-dkms
fi

if [[ $gpu == nvidia ]]; then
  say "NVIDIA: модули и modeset"
  try add_mkinitcpio_modules "nvidia nvidia_modeset nvidia_uvm nvidia_drm"
  try set_kernel_param nvidia_drm.modeset 1
  echo "Кеш шейдеров: 8 GiB через ~/.config/environment.d/99-nvidia-shader-cache.conf"
  echo "Другой размер: NVIDIA_SHADER_CACHE_SIZE=<байты> ./install.sh"

  say "DKMS: сборка модулей NVIDIA"
  if pacman -Q nvidia-open-dkms >/dev/null 2>&1; then
    if command -v dkms >/dev/null 2>&1; then
      try sudo dkms autoinstall
      dkms status || true
    else
      fail "dkms не найден — модули nvidia-open-dkms не собраны"
    fi
  else
    fail "nvidia-open-dkms не установлен"
  fi
elif [[ $gpu == amd ]]; then
  say "AMD: убираем nvidia-модули"
  try remove_mkinitcpio_modules "nvidia nvidia_modeset nvidia_uvm nvidia_drm"
  try set_kernel_param nvidia_drm.modeset ""
else
  warn "Не удалось определить GPU — MODULES и cmdline не трогаются."
fi

clean_legacy_kernel_params

MKINITCPIO_OK=1
if [[ $gpu == nvidia || $gpu == amd ]]; then
  say "Пересборка initramfs"
  if ! sudo mkinitcpio -P; then
    MKINITCPIO_OK=0
    fail "mkinitcpio -P завершился с ошибкой — загрузчик не обновляю, сначала исправь DKMS/headers"
  fi
fi

if (( MKINITCPIO_OK )); then
  say "Обновление загрузчика"
  if sudo test -f /boot/grub/grub.cfg && command -v grub-mkconfig >/dev/null 2>&1; then
    try sudo grub-mkconfig -o /boot/grub/grub.cfg
  elif command -v bootctl >/dev/null 2>&1 && [[ -d /sys/firmware/efi ]] &&
    sudo bootctl is-installed >/dev/null 2>&1; then
    # bootctl status требует root (на /boot часто 700), поэтому проверяем EFI,
    # а не вывод bootctl от обычного пользователя.
    try sudo bootctl update
    warn "Проверь /boot/loader/entries: для linux-cachyos может понадобиться отдельный пункт."
  elif command -v limine >/dev/null 2>&1; then
    warn "Limine: добавь пункт linux-cachyos в /boot/limine.conf вручную."
  else
    warn "Загрузчик не распознан — проверь пункт linux-cachyos вручную."
  fi
else
  warn "Загрузчик не обновлён: сначала исправь ошибку mkinitcpio/DKMS и запусти установщик снова."
fi

say "Кастомные записи /etc/hosts"
if [[ -s "$REPO_DIR/system/hosts" ]]; then
  hosts_tmp="$(mktemp)"
  hosts_new="$(mktemp)"
  if awk -v begin="$HOSTS_BEGIN" -v end="$HOSTS_END" '
    NR == FNR {
      if ($0 !~ /^[[:space:]]*$/ && $0 !~ /^[[:space:]]*#/) custom[$0] = 1
      next
    }
    $0 == begin { skip = 1; next }
    $0 == end   { skip = 0; next }
    !skip && !($0 in custom) { print }
  ' "$REPO_DIR/system/hosts" /etc/hosts > "$hosts_tmp"; then
    {
      cat "$hosts_tmp"
      printf '\n%s\n' "$HOSTS_BEGIN"
      awk 1 "$REPO_DIR/system/hosts"
      printf '%s\n' "$HOSTS_END"
    } > "$hosts_new"
    if [[ -s "$hosts_new" ]] && grep -q '^127\.0\.0\.1[[:space:]]*localhost' "$hosts_new"; then
      try sudo install -m 644 "$hosts_new" /etc/hosts
    else
      fail "Не удалось подготовить новый /etc/hosts (проверь system/hosts и /etc/hosts)"
    fi
  else
    fail "Не удалось прочитать /etc/hosts"
  fi
  rm -f "$hosts_tmp" "$hosts_new"
fi

say "Плагины Noctalia"
echo "Источники и включённые плагины: ~/.local/state/noctalia/settings.toml"
echo "Noctalia подтянет их git-источники при следующем запуске."

say "Планировщик: scx_bpfland + игровой режим"
try sudo install -Dm644 "$REPO_DIR/system/scx_loader.toml" /etc/scx_loader/config.toml
if command -v systemctl >/dev/null 2>&1; then
  sudo systemctl enable --now scx_loader.service 2>/dev/null ||
    warn "Не удалось включить scx_loader.service"
fi
echo "Игровой режим переключается через gamemode."

say "Режим питания: performance"
if command -v systemctl >/dev/null 2>&1; then
  sudo systemctl enable --now power-profiles-daemon.service 2>/dev/null || true
fi
if command -v powerprofilesctl >/dev/null 2>&1; then
  # Сервис только что запущен и может ещё не отвечать по D-Bus — даём ему время.
  for _ in 1 2 3 4 5; do
    powerprofilesctl set performance 2>/dev/null && break
    sleep 1
  done
  if [[ "$(powerprofilesctl get 2>/dev/null)" != "performance" ]]; then
    warn "Не удалось выставить performance — проверь power-profiles-daemon"
  fi
fi

say "Пользовательские сервисы"
if command -v systemctl >/dev/null 2>&1; then
  if systemctl --user daemon-reload 2>/dev/null; then
    systemctl --user enable --now vault-volume-lock.service 2>/dev/null ||
      warn "Не удалось включить vault-volume-lock.service"
    systemctl --user enable --now discord-openh264.timer 2>/dev/null ||
      warn "Не удалось включить discord-openh264.timer"
    systemctl --user enable --now gamemoded.service 2>/dev/null ||
      warn "Не удалось включить gamemoded.service"
    systemctl --user enable --now shelly-notifications.service 2>/dev/null ||
      warn "Не удалось включить shelly-notifications.service"
  else
    warn "Нет user-сессии systemd — включи сервисы вручную после входа."
  fi
fi

say "Shell по умолчанию: fish"
if command -v fish >/dev/null 2>&1; then
  fish_path="$(command -v fish)"
  if ! grep -qx "$fish_path" /etc/shells 2>/dev/null; then
    echo "$fish_path" | sudo tee -a /etc/shells >/dev/null || warn "Не удалось добавить fish в /etc/shells"
  fi
  current_user="$(id -un)"
  if [[ "$(getent passwd "$current_user" | cut -d: -f7)" != "$fish_path" ]]; then
    try sudo chsh -s "$fish_path" "$current_user"
  else
    echo "fish уже shell по умолчанию"
  fi
else
  warn "fish не установлен — shell по умолчанию не изменён"
fi

say "Baloo: отключаю (ломает Dolphin вне Plasma)"
if command -v balooctl6 >/dev/null 2>&1; then
  balooctl6 disable >/dev/null 2>&1 || true
fi
if command -v systemctl >/dev/null 2>&1 &&
  systemctl --user cat kde-baloo.service >/dev/null 2>&1; then
  systemctl --user mask kde-baloo.service >/dev/null 2>&1 || true
fi

say "Discord: фикс OpenH264"
if command -v systemctl >/dev/null 2>&1; then
  systemctl --user enable --now hyprcfg-discord-fix.timer 2>/dev/null ||
    warn "Не удалось включить hyprcfg-discord-fix.timer"
fi
if [[ -x "$HOME/.local/bin/hyprcfg-discord-fix" ]]; then
  "$HOME/.local/bin/hyprcfg-discord-fix" ||
    warn "Не удалось поставить фикс OpenH264"
fi
echo "Источники фикса: https://github.com/h4ze404/discord_openh264_fix"

say "Установка b4 ${B4_VERSION}"
# Конфиг кладём заранее: в --quiet установщик молча берёт отсюда URL geoip/geosite
# и качает базы из тех же источников, что прописаны в конфиге. Никаких вопросов.
try sudo mkdir -p /etc/b4
try sudo install -m 600 "$REPO_DIR/b4/b4.json" /etc/b4/b4.json
if ! curl -fsSL "$B4_INSTALL_URL" |
  sudo sh -s -- --quiet "$B4_VERSION"; then
  fail "Установщик b4 завершился с ошибкой"
fi

say "Восстановление конфига b4"
if command -v systemctl >/dev/null 2>&1; then
  sudo systemctl stop b4 2>/dev/null || true
fi
try sudo install -m 600 "$REPO_DIR/b4/b4.json" /etc/b4/b4.json
if command -v systemctl >/dev/null 2>&1; then
  try sudo systemctl enable --now b4
else
  sudo /etc/init.d/b4 restart 2>/dev/null || true
fi

say "Автоматический ребут системы"
if (( ${#ERRORS[@]} == 0 )); then
  if [[ "${HYPRCFG_NO_REBOOT:-0}" == 1 ]]; then
    say "HYPRCFG_NO_REBOOT=1 — ребут пропущен."
  else
    try sudo reboot
  fi
else
  warn "Установка завершилась с ошибками — ребут не выполняется."
fi

say "Готово"
if (( ${#ERRORS[@]} )); then
  printf '\nУстановка завершилась с ошибками (%d):\n' "${#ERRORS[@]}" >&2
  printf ' - %s\n' "${ERRORS[@]}" >&2
  echo "Полный лог: $LOG_FILE" >&2
  exit 1
fi
echo "Web UI b4: http://127.0.0.1:7000"
