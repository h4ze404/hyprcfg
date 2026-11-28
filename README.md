# hyprcfg

Конфиги Arch/CachyOS, список установленных пакетов и простой установщик.

## Что внутри

- `install.sh` — подключает репозиторий CachyOS, ставит `yay`, все пакеты из списков, драйвер под найденную видеокарту, копирует конфиги, восстанавливает `/etc/hosts`, настраивает `scx_bpfland`/Gaming и performance, подключает плагины Noctalia, включает пользовательские сервисы и ставит/настраивает `b4`.
- `packages/official.txt` — явно установленные пакеты из официальных репозиториев (без GPU-специфичных, их ставит ветвление в `install.sh`).
- `packages/aur.txt` — явно установленные AUR-пакеты.
- `packages/all.txt` — общий список явно установленных пакетов, включая вариант с AMD.
- `configs/.config/` — пользовательские конфиги из `~/.config`.
- `configs/home/` — dotfiles и файлы из домашней директории, включая:
  - `.local/bin/vault-volume-lock` — скрипт, который держит все ALSA-контролы карт с именем `Vault` на 100 % и включёнными;
  - `.local/bin/hyprcfg-discord-fix` — сторож, который ждёт появления Discord и ставит фикс OpenH264 в `~/.local`;
  - `.local/state/noctalia/settings.toml` — источники и включённые плагины Noctalia.
- `system/hosts` — кастомные записи для `/etc/hosts` (GitHub, Telegram, Discord).
- `system/scx_loader.toml` — конфиг `scx_loader`: `scx_bpfland` и режим `Gaming` по умолчанию.
- `b4/b4.json` — безопасная копия конфига b4 (кнопка **Settings → System → Backup → Скачать безопасную копию**, b4 `v1.93.0`).
- `b4/b4.service` — systemd-юнит b4 для справки; установщик b4 создаёт свой.

## Установка

```sh
git clone https://github.com/h4ze404/hyprcfg.git
cd hyprcfg
chmod +x install.sh
./install.sh
```

Скрипт запускается от обычного пользователя: `sudo` спросится при необходимости.

Версию b4 можно переопределить:

```sh
B4_VERSION=v1.93.0 ./install.sh
```

После установки web UI b4 доступен на `http://127.0.0.1:7000`.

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

`configs/home/.local/state/noctalia/settings.toml` содержит источники плагинов и список включённых:

- `h4ze404/gamemode` — плитка Gamemode в Control Center, переключает `general.allow_tearing` в Hyprland (источник `https://github.com/h4ze404/tearing_noctalia.git`);
- официальный и community-источники Noctalia.

Noctalia сама скачает плагины из этих git-источников при первом запуске после установки.

### Репозиторий CachyOS

Установщик сам добавит в `/etc/pacman.conf` секцию `[cachyos]` с `Include = /etc/pacman.d/cachyos-mirrorlist`, скачает официальный mirrorlist, если его нет, импортирует ключ `CachyOS <admin@cachyos.org>` и выполнит `pacman -Sy`. Поэтому `linux-cachyos`, `linux-cachyos-headers`, `cachyos-keyring`, `cachyos-mirrorlist`, `scx-*` и GPU-драйверы ставятся именно из CachyOS.

### Видеокарта и ядро

GPU определяется по `/sys/class/drm/card*/device/vendor` (с запасным вариантом через `lspci`):

- **NVIDIA** (`0x10de`) — ставится `nvidia-open-dkms`, `nvidia-utils`, `lib32-nvidia-utils`, `nvidia-settings`, `linux-firmware-nvidia`. В `/etc/mkinitcpio.conf` выставляется `MODULES=(nvidia nvidia_modeset nvidia_uvm nvidia_drm)`, в `/etc/kernel/cmdline` добавляется `nvidia_drm.modeset=1`. DKMS-вариант выбран намеренно: он собирает модули и для `linux-cachyos`, и для установленных `linux-zen`.
- **AMD** (`0x1002`) — ставится `mesa`, `lib32-mesa`, `vulkan-radeon`, `lib32-vulkan-radeon`, `linux-firmware-radeon` (RADV входит в `vulkan-radeon`). Модули NVIDIA из `MODULES` и параметр `nvidia_drm.modeset` удаляются.
- Если GPU не определился — пакеты драйвера и `MODULES`/`cmdline` не трогаются.

В обоих известных случаях в конце выполняется `sudo mkinitcpio -P`.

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

### Громкость Vault

`vault-volume-lock.service` запускает `~/.local/bin/vault-volume-lock`: он реагирует на события `alsactl monitor` и раз в 3 секунды делает контрольную перепроверку, выставляя 100 % и снимая mute на всех громкостных контролах карт `Vault` (в системе их две — `Vault` и `Vault_1`). Разбор вывода `amixer` идёт без внешних `sed`, поэтому расход CPU минимальный. Интервал перепроверки меняется через `VAULT_LOCK_INTERVAL` в окружении сервиса. Установщик включает сервис для текущего пользователя. Если user-сессия systemd недоступна, сервис нужно включить вручную после входа.

### Discord и OpenH264

Установщик включает `hyprcfg-discord-fix.timer`: раз в 5 минут он проверяет, появился ли нативный Discord, и если да — скачивает `install.fish` из `https://github.com/h4ze404/discord_openh264_fix` и запускает его от обычного пользователя. Фикс кладёт helper и лаунчер-обёртку в `~/.local/bin`, правит `.desktop`, включает свой `discord-openh264.timer` и ставит сам кодек в кэш Discord. После успешной установки сторож сам отключает свой таймер; при обновлении Discord кодек обновляет уже таймер upstream-фикса. Если Discord ещё не установлен, сторож просто ждёт его появления.

## Важно

- Скрипт копирует конфиги в `$HOME` с перезаписью существующих файлов.
- `settings.toml` содержит пользовательские пути (в частности, путь к обоям `~/Изображения/wallhaven-dg5kkm.jpg`) и геопозицию для погоды — при необходимости поправь их под свою систему.
- Пакеты `cachyos-*`, `linux-cachyos`, `scx-*` и подобные ставятся из репозитория CachyOS; установщик добавляет его автоматически.
- В `b4/b4.json` токен MCP заменён на `[redacted]` — это безопасно для публичного репозитория. Токен можно получить/создать заново в web UI b4.
- Не выложены кеши, cookies, базы данных, история команд, `~/.config/pulse/cookie`, `~/.config/opencode/service.json` и полный b4-бэкап `tar.gz`, так как он содержит секреты.
