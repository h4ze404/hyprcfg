# hyprcfg

Конфиги Arch/CachyOS, список установленных пакетов и простой установщик.

## Что внутри

- `install.sh` — ставит `yay`, все пакеты из списков, копирует конфиги, восстанавливает `/etc/hosts`, подключает плагины Noctalia, включает пользовательские сервисы и ставит/настраивает `b4`.
- `packages/official.txt` — явно установленные пакеты из официальных репозиториев.
- `packages/aur.txt` — явно установленные AUR-пакеты.
- `packages/all.txt` — общий список явно установленных пакетов.
- `configs/.config/` — пользовательские конфиги из `~/.config`.
- `configs/home/` — dotfiles и файлы из домашней директории, включая:
  - `.local/bin/vault-volume-lock` — скрипт, который держит все ALSA-контролы карт с именем `Vault` на 100 % и включёнными;
  - `.local/bin/hyprcfg-discord-fix` — сторож, который ждёт появления Discord и ставит фикс OpenH264 в `~/.local`;
  - `.local/state/noctalia/settings.toml` — источники и включённые плагины Noctalia.
- `system/hosts` — кастомные записи для `/etc/hosts` (GitHub, Telegram, Discord).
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

### Громкость Vault

`vault-volume-lock.service` запускает `~/.local/bin/vault-volume-lock`: он реагирует на события `alsactl monitor` и раз в 3 секунды делает контрольную перепроверку, выставляя 100 % и снимая mute на всех громкостных контролах карт `Vault` (в системе их две — `Vault` и `Vault_1`). Разбор вывода `amixer` идёт без внешних `sed`, поэтому расход CPU минимальный. Интервал перепроверки меняется через `VAULT_LOCK_INTERVAL` в окружении сервиса. Установщик включает сервис для текущего пользователя. Если user-сессия systemd недоступна, сервис нужно включить вручную после входа.

### Discord и OpenH264

Установщик включает `hyprcfg-discord-fix.timer`: раз в 5 минут он проверяет, появился ли нативный Discord, и если да — скачивает `install.fish` из `https://github.com/h4ze404/discord_openh264_fix` и запускает его от обычного пользователя. Фикс кладёт helper и лаунчер-обёртку в `~/.local/bin`, правит `.desktop`, включает свой `discord-openh264.timer` и ставит сам кодек в кэш Discord. После успешной установки сторож сам отключает свой таймер; при обновлении Discord кодек обновляет уже таймер upstream-фикса. Если Discord ещё не установлен, сторож просто ждёт его появления.

## Важно

- Скрипт копирует конфиги в `$HOME` с перезаписью существующих файлов.
- `settings.toml` содержит пользовательские пути (в частности, путь к обоям `~/Изображения/wallhaven-dg5kkm.jpg`) и геопозицию для погоды — при необходимости поправь их под свою систему.
- Пакеты `cachyos-*`, `linux-cachyos`, `scx-*` и подобные требуют репозиториев CachyOS.
- В `b4/b4.json` токен MCP заменён на `[redacted]` — это безопасно для публичного репозитория. Токен можно получить/создать заново в web UI b4.
- Не выложены кеши, cookies, базы данных, история команд, `~/.config/pulse/cookie`, `~/.config/opencode/service.json` и полный b4-бэкап `tar.gz`, так как он содержит секреты.
