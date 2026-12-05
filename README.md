# Arch Linux + Umbriel (Wayland) dotfiles

Репозиторий хранит конфиги и скрипт для установки рабочего окружения на Arch Linux:

- Umbriel (Wayland compositor, scrolling layout) + конфиг `~/.config/umbriel/config.toml`
- Noctalia shell (панель/виджеты/уведомления) + плагины
- `ly` как display manager на `tty2`
- `b4` — прозрачный прокси обхода DPI (Zapret fork) для игр и Discord/YouTube

## Что делает `install.sh`

Скрипт можно запускать повторно — он использует `--needed` и не должен ломать уже установленные пакеты.

1. Ставит `curl`, если его ещё нет.
2. Копирует конфиги из `configs/` в `$HOME` (конфиги применяются даже если дальше что-то упадёт).
3. Подключает репозиторий CachyOS (ключ, зеркала, `[cachyos]` в `/etc/pacman.conf`).
4. Ставит `cachyos/pacman`, `cachyos/pahole`, ядро `linux-cachyos` + headers, собирает UKI и делает CachyOS ядром по умолчанию (bootctl).
5. Ставит пакеты из `packages/official.txt` и AUR-пакеты из `packages/aur.txt` (через `yay`).
6. Включает `ly@tty2`, `scx_loader` (bpfland, Gaming), `power-profiles-daemon` (performance), пользовательские сервисы.
7. Устанавливает/обновляет `b4` (конфиг `b4/b4.json`).
8. Применяет системные настройки из `system/` (hosts, scx_loader.toml).
9. Делает авто-ребут при успешной установке.

Лог: `~/hyprcfg-install.log` (или `$HYPRCFG_LOG`).

## Установка

```bash
git clone https://github.com/h4ze404/hyprcfg.git
cd hyprcfg
bash install.sh
```

Свой URL b4-установщика (если официальный недоступен):

```bash
B4_INSTALL_URL='https://.../install.sh' ./install.sh
```

Своя версия b4:

```bash
B4_VERSION=v1.93.0 ./install.sh
```

Не перезагружать систему после успешной установки:

```bash
HYPRCFG_NO_REBOOT=1 ./install.sh
```

## Структура

```text
.
├── install.sh
├── packages/
│   ├── all.txt          # объединённый список
│   ├── official.txt     # pacman / CachyOS
│   └── aur.txt          # AUR (yay)
├── configs/
│   ├── FILES.txt
│   ├── .config/
│   │   ├── umbriel/config.toml
│   │   ├── xdg-desktop-portal/umbriel-portals.conf
│   │   ├── noctalia/...
│   │   ├── shelly/...
│   │   └── ...
│   └── home/            # файлы в $HOME (.bashrc, .local/bin, .local/share/wallpapers, noctalia state, ...)
├── b4/
│   └── b4.json
└── system/
    ├── hosts
    └── scx_loader.toml
```

## Umbriel

- Конфиг: `~/.config/umbriel/config.toml` (портирован из предыдущего Hyprland-набора).
- Layout: `scrolling` (бесконечная лента колонок), gaps 5, border 2, radius 8.
- Мониторы: `HDMI-A-1` 1920x1080@100 (0,0), `HDMI-A-2` 1920x1080@75 (1920,0).
- Клавиатура: `us,ru`, переключение `Alt+Shift`.
- Курсор: `Bibata-Modern-Ice`, size 24.
- Автозапуск: xsettingsd, cursor fix, noctalia, easyeffects, discord, steam, Telegram, shelly-ui.

## Noctalia

Обои: `configs/home/.local/share/wallpapers/wallhaven-8373kj.png` устанавливаются в `~/.local/share/wallpapers/` и прописываются во всех секциях `[wallpaper.*]`.

Включённые плагины:

- `h4ze404/gamemode` — плитка Gamemode в Control Center.
- `dotnetrob/cat` — виджет CPU в баре.
- `noctalia/screen_recorder` — запись экрана и replay-буфер (`SUPER + SHIFT + R`), 1920×1080, 120 fps, CFR, звук `both`, replay 120 с на диск; в баре у часов — индикатор записи (скрывается когда запись не идёт).
- `noctalia/wallhaven` — панель и шорткат выбора обоев Wallhaven.

Панель: `start = workspaces, cat, ram`; `center = audio_visualizer, screen_recorder, clock, audio_visualizer`; `end = media, tray, notifications, volume, brightness, battery, keyboard_layout, session`.

Control Center: скрыты вкладки `monitor`, `power`, `network`, `bluetooth`; шорткаты — `nightlight`, `h4ze404/gamemode:toggle`, `wallpaper`, `noctalia/wallhaven:shortcut`, `noctalia/screen_recorder:toggle`.

## Горячие клавиши (Umbriel)

| Клавиши | Действие |
| --- | --- |
| `SUPER + Q` | Закрыть окно |
| `SUPER + T` | Терминал (`kitty`) |
| `SUPER + E` | Файловый менеджер (`dolphin`) |
| `SUPER + B` | Браузер (`google-chrome-stable`) |
| `SUPER + A` | Maximize to edges |
| `SUPER + W` | Плавающий режим (toggle) |
| `SUPER + D` | Maximize (toggle) |
| `SUPER + F` | Fullscreen (toggle) |
| `SUPER + стрелки` | Фокус окна |
| `SUPER + SHIFT + A/D` | Фокус влево/вправо (альтернатива стрелкам) |
| `SUPER + SHIFT + стрелки` | Перемещение окна/колонки |
| `SUPER + Z` | Переключиться на следующий монитор |
| `SUPER + SHIFT + Z` | Перенести окно на следующий монитор |
| `SUPER + CTRL + стрелки` | Фокус монитора по направлению |
| `SUPER + 1..0` | Рабочий стол 1..10 |
| `SUPER + SHIFT + 1..0` | Переместить окно на рабочий стол 1..10 |
| `SUPER + C` | Scratchpad toggle |
| `SUPER + SHIFT + S` | Скриншот области (`grim` + `slurp`) |
| `SUPER + SHIFT + R` | Запись экрана (Noctalia screen recorder) |
| `SUPER + Space` | Noctalia launcher |
| `SUPER + X` | Noctalia Control Center (System) |
| `SUPER + V` | Noctalia clipboard history |
| `SUPER + Escape` | `btop` |
| `SUPER + Tab` | Overview (обзор рабочих столов/окон) |
| `SUPER + F1` | Показать все хоткеи (cheatsheet) |
| `SUPER + колесо` | Скролл ленты колонок |
| `XF86*` | Громкость/яркость/медиа (wpctl/brightnessctl/playerctl) |

## b4

- Конфиг репо: `b4/b4.json` → устанавливается в `/etc/b4/b4.json`
- Кастомный DNS в конфиге b4: `127.0.0.1:5353`
- `b4.service` запускается после `dnscrypt-proxy.socket` и `network-online.target`
- Системный резолв: `systemd-resolved` на `127.0.0.53`

`b4` теперь управляется только через systemd unit.

## Важно

- После `git pull` повторно запусти `bash install.sh`.
- Секреты (SSH/PGP ключи, токены, пароли) не храни в репозитории.
- `configs/home/.local/state/noctalia/` содержит состояние shell (настройки/плагины) — перед коммитом проверяй, что туда не попали лишние личные данные.
