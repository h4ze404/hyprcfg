# hyprcfg

Конфиги Arch/CachyOS, список установленных пакетов и простой установщик.

## Что внутри

- `install.sh` — подключает репозиторий CachyOS, ставит `yay`, все пакеты из списков, драйвер под найденную видеокарту, копирует конфиги, восстанавливает `/etc/hosts`, настраивает `scx_bpfland`/Gaming и performance, подключает плагины Noctalia, включает пользовательские сервисы и ставит/настраивает `b4`.
- `packages/official.txt` — явно установленные пакеты из официальных репозиториев, точная копия `pacman -Qqen` с этой машины.
- `packages/aur.txt` — явно установленные AUR-пакеты, точная копия `pacman -Qqem`.
- `packages/all.txt` — все явно установленные пакеты (`pacman -Qqe`): официальные + AUR.
- `configs/.config/` — пользовательские конфиги из `~/.config`.
- `configs/home/` — dotfiles и файлы из домашней директории, включая:
  - `.hidden` — список скрываемых папок (Видео, Документы, Загрузки, Изображения, Музыка, Общедоступные, Проекты, Рабочий стол, Шаблоны, `Pictures`, `Desktop`);
  - `.local/bin/vault-volume-lock` — скрипт, который держит все ALSA-контролы карт с именем `Vault` на 100 % и включёнными;
  - `.local/bin/hyprcfg-discord-fix` — сторож, который ждёт появления Discord и ставит фикс OpenH264 в `~/.local`;
  - `.local/bin/hidden-desktop.py` — скрывает окно под курсором в `special:magic` и возвращает его обратно повторным нажатием с курсором на нём (`SUPER+SHIFT+C`);
  - `.local/bin/screenshot.sh` — скриншот области через `slurp` + `grim` + `wl-copy` (`SUPER+SHIFT+S`);
  - `.local/bin/set-xcursor-xresources.sh` — выносит тему курсора в Xresources для XWayland-приложений;
  - `.local/state/noctalia/settings.toml` — полный конфиг Noctalia: источники и включённые плагины, их настройки, панель, Control Center, тема и обои;
- `system/hosts` — кастомные записи для `/etc/hosts` (GitHub, Telegram, Discord).
- `system/scx_loader.toml` — конфиг `scx_loader`: `scx_bpfland` и режим `Gaming` по умолчанию.
- `b4/b4.json` — безопасная копия конфига b4 (кнопка **Settings → System → Backup → Скачать безопасную копию**, b4 `v1.93.0`).
- `b4/b4.service` — systemd-юнит b4 для справки; установщик b4 создаёт свой.

## Установка

```sh
git clone https://github.com/h4ze404/hyprcfg.git
cd hyprcfg
bash install.sh
```

Запуск через `bash install.sh` работает независимо от исполняемого бита файла (GitHub Web UI загружает его как `100644`). Сам установщик после копирования выставляет `+x` на все helper-скрипты в `~/.local/bin`. Скрипт запускается от обычного пользователя: `sudo` спросится при необходимости.

Установщик пишет полный лог в `~/hyprcfg-install.log` (путь можно переопределить через `HYPRCFG_LOG`). Конфиги копируются в самом начале, поэтому dotfiles и настройки Hyprland останутся на месте, даже если какой-то пакет или драйвер не встанет. Ошибки отдельных шагов не обрывают установку: в конце печатается список того, что не получилось, и скрипт завершается с кодом 1.

Версию b4 можно переопределить:

```sh
B4_VERSION=v1.93.0 ./install.sh
```

Установщик b4 запускается с `--quiet`: мастер (**GeoIP/GeoSite**, источники вроде RUNET Freedom и прочие вопросы) не показывается. Перед установкой в `/etc/b4/b4.json` кладётся сохранённый конфиг, поэтому базы качаются из прописанных в нём источников; после установки конфиг настаивается заново. web UI b4 доступен на `http://127.0.0.1:7000`.

### Если установка прервалась

Конфиги копируются до установки пакетов, поэтому Hyprland и dotfiles должны появиться даже при ошибке. Полный лог лежит в `~/hyprcfg-install.log`. После исправления причины просто запусти `bash install.sh` ещё раз — установщик идемпотентен и дошьёт недостающее.

Если не грузится новое ядро, собери диагностику и пришли её:

```sh
{
  echo '== packages =='
  pacman -Q linux linux-cachyos linux-cachyos-headers linux-zen linux-zen-headers linux-headers nvidia-open-dkms nvidia-utils dkms pahole 2>&1
  echo '== dkms =='; dkms status 2>&1
  echo '== boot =='; bootctl status 2>&1 | head -30; ls -l /boot 2>&1; ls -l /boot/loader/entries 2>&1
  echo '== presets =='; ls /etc/mkinitcpio.d 2>&1
  echo '== cmdline =='; cat /etc/kernel/cmdline 2>&1
  echo '== gpu =='; lspci -nn | grep -Ei 'vga|3d|display'
  echo '== pacman log =='; tail -80 /var/log/pacman.log
} > ~/hyprcfg-diag.txt 2>&1
```

Для GRUB установщик сам вызывает `grub-mkconfig`. Для systemd-boot проверь `/boot/loader/entries`: пункт для `linux-cachyos` может понадобиться создать вручную. Для Limine добавь `linux-cachyos` в `/boot/limine.conf` вручную.

## Что делает установщик дополнительно

### `/etc/hosts`

Кастомные записи из `system/hosts` вставляются в `/etc/hosts` между маркерами:

```
# >>> hyprcfg custom hosts >>>
...
# <<< hyprcfg custom hosts <<<
```

Повторный запуск не дублирует записи: старый блок сначала удаляется.

### Плагины Noctalia

`configs/home/.local/state/noctalia/settings.toml` — полный рабочий конфиг: источники, включённые плагины, настройки плагинов, виджеты, тема и обои.

Источники плагинов:

- `official` — `https://github.com/noctalia-dev/official-plugins`;
- `community` — `https://github.com/noctalia-dev/community-plugins`;
- `tearing-noctalia` — `https://github.com/h4ze404/tearing_noctalia.git`.

Включённые плагины:

- `h4ze404/gamemode` — плитка Gamemode в Control Center, переключает `general.allow_tearing` в Hyprland;
- `dotnetrob/cat` — виджет `cat` в верхней панели (показывает загрузку CPU);
- `noctalia/screen_recorder` — запись экрана и replay-буфер (`SUPER + SHIFT + R`), настройки: 1920×1080, 120 fps, CFR, звук `both`, replay 120 с на диск; в баре у часов — индикатор записи (скрывается когда запись не идёт).
- `noctalia/wallhaven` — панель и шорткат выбора обоев Wallhaven.

Панель: `start = workspaces, cat, ram`; `center = audio_visualizer, screen_recorder, clock, audio_visualizer`; `end = media, tray, notifications, volume, brightness, battery, keyboard_layout, session`.

Control Center: скрыты вкладки `monitor`, `power`, `network`, `bluetooth`; шорткаты — `nightlight`, `h4ze404/gamemode:toggle`, `wallpaper`, `noctalia/wallhaven:shortcut`, `noctalia/screen_recorder:toggle`.

Тема — community-палитра `Rosey AMOLED` (`configs/home/.local/state/noctalia/community-palettes/Rosey%20AMOLED.json`), обои — стандартные из пакета Noctalia: `/usr/share/noctalia/assets/noctalia-wallpaper.png`. `install.sh` принудительно выставляет этот путь во всех секциях `[wallpaper.*]` после копирования конфигов. Блокировка через 600 с, выключение экрана через 660 с, погода для `Замишево`.

Noctalia сама скачает код плагинов из git-источников при первом запуске после установки; настройки плагинов уже лежат в `settings.toml`.

### Репозиторий CachyOS

Установщик сам добавит в `/etc/pacman.conf` секцию `[cachyos]` с `Include = /etc/pacman.d/cachyos-mirrorlist`, скачает официальный mirrorlist, если его нет, импортирует ключ `CachyOS <admin@cachyos.org>` и выполнит `pacman -Sy`. Поэтому `linux-cachyos`, `linux-cachyos-headers`, `cachyos-keyring`, `cachyos-mirrorlist`, `scx-*` и GPU-драйверы ставятся именно из CachyOS.

Отдельно до установки всех пакетов ставится `pahole` из CachyOS: `linux-cachyos-headers` требует `pahole>=1:1.32-2`, а в `extra` может лежать более старый `1:1.32-1`. Если поставить `pahole` из `extra`, транзакция упадёт с `unable to satisfy dependency 'pahole>=1:1.32-2' required by linux-cachyos-headers`. Принудительный выбор `cachyos/pahole` через `pacman --needed` обновит уже установленную старую версию и не понизит более новую.

### Видеокарта и ядро

GPU определяется по `/sys/class/drm/card*/device/vendor` (с запасным вариантом через `lspci`):

- **NVIDIA** (`0x10de`) — ставится `nvidia-open-dkms`, `nvidia-utils`, `lib32-nvidia-utils`, `nvidia-settings`, `linux-firmware-nvidia`. В `/etc/mkinitcpio.conf` модули `nvidia nvidia_modeset nvidia_uvm nvidia_drm` **добавляются** к существующему списку `MODULES`, не затирая `encrypt`, `lvm2` и другие; в `/etc/kernel/cmdline` (systemd-boot/UKI) или в `GRUB_CMDLINE_LINUX_DEFAULT` файла `/etc/default/grub` (GRUB) добавляется `nvidia_drm.modeset=1`. DKMS-вариант выбран намеренно: он собирает модули и для `linux-cachyos`, и для установленных `linux-zen` и `linux`. Для этого установщик доустанавливает headers для каждого установленного ядра (`linux-headers`, `linux-zen-headers`, `linux-cachyos-headers` и т.п.): без заголовков DKMS не соберёт модуль, а `mkinitcpio -P` упадёт на пресете этого ядра.
- **AMD** (`0x1002`) — ставится `mesa`, `lib32-mesa`, `vulkan-radeon`, `lib32-vulkan-radeon`, `linux-firmware-radeon` (RADV входит в `vulkan-radeon`). Из `MODULES` удаляются только nvidia-модули, остальные остаются; параметр `nvidia_drm.modeset` убирается.
- Если GPU не определился — пакеты драйвера и `MODULES`/`cmdline` не трогаются.

После установки NVIDIA-пакетов установщик отдельно запускает `sudo dkms autoinstall` и печатает `dkms status`, чтобы было видно, для каких ядер модуль собрался. Затем в обоих известных случаях выполняется `sudo mkinitcpio -P`; ошибка этого шага попадает в итоговый список, но не мешает конфигам и остальным настройкам. Если `mkinitcpio -P` упал, загрузчик не обновляется — чтобы не добавить пункт с нерабочим initramfs; сначала нужно исправить DKMS/headers и запустить установщик снова.

В конце установщик пытается обновить загрузчик: `grub-mkconfig` для GRUB, `bootctl update` для systemd-boot. Для Limine автоматически ничего не делает — установщик предупреждает, что пункт `linux-cachyos` нужно добавить в `/boot/limine.conf` вручную. Если загрузчик не распознан, тоже будет предупреждение.

### Кеш шейдеров NVIDIA

Лимит дискового кеша шейдеров поднят с более мелкого значения по умолчанию до **8 GiB** (`8589934592` байт). Переменные `__GL_SHADER_DISK_CACHE=1` и `__GL_SHADER_DISK_CACHE_SIZE=8589934592` прописаны в:

- `configs/home/.config/environment.d/99-nvidia-shader-cache.conf` — для сессии/приложений;
- `configs/home/.bashrc` и `configs/home/.profile` — для bash-логинов;
- `configs/.config/fish/config.fish` — для fish.

Драйвер использует стандартный путь `$XDG_CACHE_HOME/nvidia/GLCache/` (у тебя это `~/.cache/nvidia/`), поэтому существующий кеш не ломается. Другой размер можно задать при запуске: `NVIDIA_SHADER_CACHE_SIZE=16106127360 ./install.sh` (15 GiB). Уже запущенные приложения подхватят новое значение после перелогина/перезапуска сессии.

### scx_bpfland и Gamemode

`system/scx_loader.toml` ставится в `/etc/scx_loader/config.toml`, включён `scx_loader.service`. По умолчанию запускается `scx_bpfland` в режиме `Gaming` (`-m all`); остальные режимы также прописаны. Переключение в Gaming идёт через `gamemoded.service`, который установщик включает для пользователя.

### Режим питания

Включается `power-profiles-daemon.service` и выполняется `powerprofilesctl set performance`.

### Ly и uwsm

Пакеты `ly` и `uwsm` есть в `packages/official.txt`, а установщик дополнительно проверяет их наличие и при необходимости доустанавливает. Затем он включает `ly@tty2.service` — TUI-менеджер появляется на `tty2` автоматически при загрузке. Другой TTY можно задать переменной: `LY_TTY=tty3 ./install.sh`. В списке сессий Ly доступна `hyprland-uwsm` (а также обычная `hyprland`).

### Громкость Vault

`vault-volume-lock.service` запускает `~/.local/bin/vault-volume-lock`: он реагирует на события `alsactl monitor` и раз в 3 секунды делает контрольную перепроверку, выставляя 100 % и снимая mute на всех громкостных контролах карт `Vault` (в системе их две — `Vault` и `Vault_1`). Разбор вывода `amixer` идёт без внешних `sed`, поэтому расход CPU минимальный. Интервал перепроверки меняется через `VAULT_LOCK_INTERVAL` в окружении сервиса. Установщик включает сервис для текущего пользователя. Если user-сессия systemd недоступна, сервис нужно включить вручную после входа.

### Discord и OpenH264

Установщик включает `hyprcfg-discord-fix.timer`: раз в 5 минут он проверяет, появился ли нативный Discord, и если да — скачивает `install.fish` из `https://github.com/h4ze404/discord_openh264_fix` и запускает его от обычного пользователя. Фикс кладёт helper и лаунчер-обёртку в `~/.local/bin`, правит `.desktop`, включает свой `discord-openh264.timer` и ставит сам кодек в кэш Discord. После успешной установки сторож сам отключает свой таймер; при обновлении Discord кодек обновляет уже таймер upstream-фикса. Если Discord ещё не установлен, сторож просто ждёт его появления.

## Файловый менеджер

- `dolphin` — файловый менеджер по умолчанию везде: `SUPER + E`, `inode/directory` в `mimeapps.list`, открытие папок из приложений.
- Тёмная тема Dolphin/Ark задаётся `ColorScheme=BreezeDark` в `kdeglobals` и `dolphinrc`. Сам цветовой схемы `BreezeDark.colors` кладётся в `~/.local/share/color-schemes/`, поэтому тёмный фон и белый текст не зависят от установленного `plasma-workspace`.
- Файловые диалоги Chrome, Telegram и других GTK-приложений идут через портал: `hyprland-portals.conf` направляет `FileChooser` в GTK-портал, `GTK_USE_PORTAL=1`. `QT_QPA_PLATFORMTHEME=xdgdesktopportal` даёт тёмную палитру Qt/KDE-приложениям.
- `tfm`, `yazi` и `xdg-desktop-portal-termfilechooser` удалены из конфигов и списков пакетов. Thunar не используется.

## Текстовые файлы и Neovim

`~/.config/nvim/init.lua` делает Neovim редактором для любых текстовых файлов: известные форматы получают встроенный `filetype` и подсветку, а файлы с неизвестным расширением или без него открываются как `text`. Бинарные файлы (с NUL-байтами) не трогаются. `~/.local/share/applications/nvim.desktop` запускает Neovim в `kitty`, а `mimeapps.list` назначает его по умолчанию для `text/plain` и большого набора текстовых MIME-типов.

## Горячие клавиши

Источник — `configs/.config/hypr/hyprland.lua`. Основной модификатор `SUPER` — клавиша Windows. Раскладки `us,ru` переключаются `Alt+Shift` (`grp:alt_shift_toggle`).

### Окна и рабочие столы

| Комбинация | Действие |
| --- | --- |
| `SUPER + Q` | Закрыть окно |
| `SUPER + M` | Выйти из Hyprland (`hyprshutdown`, иначе `exit`) |
| `SUPER + T` | Терминал `kitty` |
| `SUPER + E` | Файловый менеджер `dolphin` |
| `SUPER + B` | Браузер `google-chrome-stable` |
| `SUPER + A` | Развернуть плавающее окно на весь экран, оставив его плавающим; повтор — вернуть прежний размер |
| `SUPER + W` | Включить/выключить плавающее состояние окна (toggle floating) |
| `SUPER + D` | Развернуть окно на весь экран / вернуть (maximized) |
| `SUPER + F` | Полноэкранный режим / вернуть |
| `SUPER + P` | Pseudo-window (призрачное окно) |
| `SUPER + J` | `togglesplit` (только dwindle) |
| `SUPER + ←` / `→` / `↑` / `↓` | Переместить фокус по направлению |
| `SUPER + 1…9,0` | Перейти на рабочий стол `1…10` (`0` = десятый) |
| `SUPER + SHIFT + 1…9,0` | Переместить активное окно на рабочий стол `1…10` |
| `SUPER + mouse_down` / `mouse_up` | Следующий / предыдущий существующий рабочий стол |
| `SUPER + ЛКМ` + тянуть | Переместить окно |
| `SUPER + ПКМ` + тянуть | Изменить размер окна |
| `SUPER + C` | Scratchpad: выглянуть в специальный workspace `magic` |
| `SUPER + SHIFT + C` | `~/.local/bin/hidden-desktop.py` (спрятать/вернуть окно под курсором) |
| `SUPER + SHIFT + S` | Скриншот области: сохранить в `~/Изображения/Screenshots` и скопировать в буфер |
| `SUPER + SHIFT + R` | Noctalia: начать/остановить запись экрана (screen recorder) |
| `SUPER + Space` | Noctalia: открыть/закрыть лаунчер |
| `SUPER + X` | Noctalia: панель `Control Center → System` (CPU/RAM и т.д.) |
| `SUPER + V` | Noctalia: история буфера обмена |
| `SUPER + Escape` | `kitty -e btop` (диспетчер задач) |

### Мультимедиа и яркость

Все привязки мультимедиа работают и на заблокированном экране; громкость и яркость ещё и повторяются при удержании.

| Клавиша | Действие |
| --- | --- |
| `XF86AudioRaiseVolume` | Громкость output `+5%` с ограничением `1` (`wpctl set-volume -l 1`) |
| `XF86AudioLowerVolume` | Громкость output `-5%` |
| `XF86AudioMute` | Mute output |
| `XF86AudioMicMute` | Mute микрофона |
| `XF86MonBrightnessUp` / `Down` | Яркость `+5%` / `-5%` (резервный бинд; основное управление — Noctalia) |
| `XF86AudioNext` / `Prev` | Следующий / предыдущий трек (резервный бинд; основное управление — Noctalia) |
| `XF86AudioPlay` / `Pause` | Play/pause (резервный бинд; основное управление — Noctalia) |

`brightnessctl`, `playerctl` и `hyprshutdown` **в списки не входят**: яркость и медиа обеспечивает Noctalia, а `SUPER + M` fallback-ится на `hyprctl`. Зато `curl`, `slurp`, `grim` и `wl-clipboard` добавлены в `packages/official.txt`, поэтому скриншот по `SUPER + SHIFT + S` работает сразу (`screenshot.sh` сначала ищет локальные копии в `~/.local/bin`, потом пакеты в `PATH`). `xdg-user-dirs`, `xorg-xprop` и `zenity` приходят как зависимости; `brightnessctl`/`playerctl` при желании можно доставить вручную.

### Жесты

- Горизонтальный swipe тремя пальцами — переключение рабочих столов.
- Для device `epic-mouse-v1` задана чувствительность `-0.5`; остальной указатель работает без ускорения (`accel_profile = flat`, `sensitivity = 0`).

## Автозапуск

### При старте Hyprland

Событие `hyprland.start` в `hyprland.lua` запускает по порядку:

1. `xsettingsd -c ~/.xsettingsd` — только если процесс ещё не запущен;
2. `~/.local/bin/set-xcursor-xresources.sh` — курсор и Xresources;
3. `noctalia` — панель/лаунчер/Control Center;
4. `easyeffects` — эквалайзер и эффекты звука;
5. `discord`;
6. `steam`;
7. `Telegram`.

### XDG autostart

- `~/.config/autostart/com.github.wwmm.easyeffects.desktop` → `easyeffects --hide-window --service-mode` (сервис Easy Effects без окна).

### systemd user (включает установщик)

| Юнит | Когда стартует | Что делает |
| --- | --- | --- |
| `vault-volume-lock.service` | Всегда, `Restart=always` | Держит ALSA-контролы карт `Vault` на 100 % без mute |
| `discord-openh264.timer` | Через 2 мин после загрузки и каждые 6 ч | Проверяет/ставит кодек OpenH264 через `discord-openh264-fix` |
| `hyprcfg-discord-fix.timer` | Через 1 мин после загрузки и каждые 5 мин | Ждёт появления Discord, запускает установщик фикса из GitHub; после успешной установки сам отключается |
| `gamemoded.service` | При входе пользователя | Демон Gamemode (переключение `scx_loader` в Gaming и плитка Noctalia) |

### systemd system (включает установщик)

| Юнит | Что делает |
| --- | --- |
| `ly@tty2.service` | Показывает TUI-менеджер Ly на `tty2` сразу после загрузки |
| `scx_loader.service` | Загружает `scx_bpfland` в режиме `Gaming` по умолчанию |
| `power-profiles-daemon.service` | Держит профиль питания `performance` |
| `b4.service` | Фоновая синхронизация b4, Web UI на `http://127.0.0.1:7000` |

### Оболочка

- fish при интерактивном запуске в tty показывает `fastfetch` (переменная `FASTFETCH_SHOWN` защищает от повтора во вложенных оболочках).
- `TZ=Europe/Moscow` задан в `~/.config/environment.d/99-timezone.conf`, `~/.bashrc` и `~/.profile`; лимит кеша шейдеров NVIDIA 8 GiB — в `~/.config/environment.d/99-nvidia-shader-cache.conf`, `~/.bashrc`, `~/.profile` и `~/.config/fish/config.fish`.

## Важно

- Скрипт копирует конфиги в `$HOME` с перезаписью существующих файлов.
- Обои Noctalia — стандартные, из пакета: `/usr/share/noctalia/assets/noctalia-wallpaper.png`, без пользовательских картинок. Установщик отдельно перезаписывает все `path = ...` в `[wallpaper.*]`, так что после `install.sh` обои всегда стандартные. Погода настроена на `Замишево`, при необходимости поправь адрес под свою систему.
- Тема курсора `Bibata-Modern-Ice` ставится автоматически: `bibata-cursor-theme` есть в `packages/official.txt` и дополнительно проверяется в `install.sh`; имя курсора прописано в `hyprland.lua`, GTK 3/4 и `~/.icons/default/index.theme`.
- Пакеты `cachyos-*`, `linux-cachyos`, `scx-*` и подобные ставятся из репозитория CachyOS; установщик добавляет его автоматически.
- В `b4/b4.json` токен MCP заменён на `[redacted]` — это безопасно для публичного репозитория. Токен можно получить/создать заново в web UI b4.
- Не выложены кеши, cookies, базы данных, история команд, `~/.config/pulse/cookie`, `~/.config/opencode/service.json` и полный b4-бэкап `tar.gz`, так как он содержит секреты.
- Внешний бинарник `browse` (интеграция OpenCode) в репозиторий не входит: он нужен только если используется соответствующая интеграция.
