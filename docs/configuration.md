# Конфигурация tty-btw

Документ описывает текущую kmscon-архитектуру, пути, настройки и жизненный
цикл установки.

## 1. Архитектура

```
kmscon (tty1, Nerd Font)
  -> tty-btw-login (PAM, TUI в стиле greetd)
     -> Rice:  tty-btw -> tmux
     -> Shell: fish
  -> fallback: /etc/issue + /bin/login
```

- `kmscon` — userspace-консоль на DRM/KMS; заменяет kernel VT и getty на
  tty1, умеет TTF/Nerd Font, XKB-раскладки, мышь и scrollback.
- `tty-btw-login` — обёртка и TUI-греетер: PAM-аутентификация, выбор
  пользователя и сессии, часы, reboot/poweroff. При сбое запускает
  обычный `/bin/login`.
- `fish` — логин-шелл. При `TERM=kmscon` конфиг автоматически запускает
  `tty-btw`.
- `tmux` — композитор: сессии = рабочие пространства, окна = приложения,
  панели = тайлинг, popup'ы = плавающий слой.
- Никакого Wayland, X11 и QML.

## 2. Пути

| Путь | Что значит |
| --- | --- |
| `~/.local/share/tty-btw/current` | активный снапшот |
| `~/.local/share/tty-btw/previous` | предыдущий снапшот |
| `~/.local/share/tty-btw/versions/<id>/` | версия + payload |
| `~/.config/tty-btw/settings.json` | пользовательские настройки |
| `~/.local/state/tty-btw/version` | версия, коммит, снапшот |
| `~/.cache/tty-btw/` | кэш, лог установщика |
| `~/.local/bin/tty-btw` | ссылка на launcher |
| `/etc/kmscon/kmscon.conf` | конфиг kmscon |
| `/etc/kmscon/kmscon.conf.tty-btw.bak` | бэкап старого конфига |
| `/etc/issue` | цветной логотип-fallback для входа |
| `/etc/issue.tty-btw.bak` | бэкап старого issue |
| `/usr/local/bin/tty-btw-login` | обёртка входа, которую запускает kmscon |
| `/usr/local/lib/tty-btw/login.py` | TUI-греетер |
| `/var/lib/tty-btw/last-user` | последний успешный пользователь |
| `/var/log/tty-btw-login.log` | лог греетера |

Установщик пишет в XDG-каталоги, `/etc/kmscon`, `/etc/issue` и
`/usr/local`. `--no-system` пропускает системные изменения. Файлы
`/var/lib` и `/var/log` создаёт сам греетер при первом входе.

## 3. `settings.json`

```json
{
  "profile": "kmscon",
  "theme": {"activePreset": ""},
  "keyboard": {"layout": "us,ru", "toggle": "alt_shift"}
}
```

| Ключ | Значения | Что значит |
| --- | --- | --- |
| `profile` | `kmscon`, `vt16`, `truecolor` | целевой профиль палитры; сейчас консоль всегда kmscon |
| `theme.activePreset` | имя пресета или `""` | будущая активная палитра |
| `keyboard.layout` | `us,ru`, `us`, ... | XKB-раскладка kmscon |
| `keyboard.toggle` | `alt_shift`, `ctrl_shift`, `win_space`, `caps_lock` | переключатель раскладки |

Файл создаётся один раз и при обновлении только дополняется.

## 4. kmscon

`/etc/kmscon/kmscon.conf` генерируется установщиком:

```ini
font-engine=freetype
font-name=JetBrainsMono Nerd Font Mono
font-size=16
term=kmscon
no-issue
login=/usr/local/bin/tty-btw-login
xkb-model=pc105
xkb-layout=us,ru
xkb-options=grp:alt_shift_toggle
mouse
no-blink
sb-size=10000
palette=custom
palette-background=20,20,23
palette-foreground=198,196,192
palette-black=28,28,31
palette-dark-grey=78,78,84
palette-light-grey=145,143,140
palette-white=205,203,198
palette-red=170,95,100
palette-light-red=192,115,120
palette-green=125,155,130
palette-light-green=145,175,150
palette-yellow=180,160,115
palette-light-yellow=200,180,135
palette-blue=110,140,175
palette-light-blue=130,160,195
palette-magenta=155,125,170
palette-light-magenta=175,145,190
palette-cyan=105,155,160
palette-light-cyan=125,175,180
```

`no-issue` отключает печать `/etc/issue` самим kmscon: логотип рисует
греетер. `no-blink` убирает мигание курсора и blink-атрибутов, поэтому
экран входа не «дёргается». `login=` указывает kmscon запускать
`tty-btw-login` вместо `/bin/login`.

`/etc/issue` остаётся как fallback: обёртка печатает его и запускает
`/bin/login`, если Python/TUI недоступны.

Установщик:

- ставит `kmscon`, `fontconfig` и `ttf-jetbrains-mono-nerd`;
- сохраняет старый конфиг в `kmscon.conf.tty-btw.bak` и старый issue в
  `issue.tty-btw.bak`;
- ставит `tty-btw-login` в `/usr/local` и добавляет `login=` в конфиг;
- отключает `getty@tty1` и включает `kmsconvt@tty1`;
- если был включён старый `greetd`, отключает его;
- меняет логин-шелл пользователя на `fish`.

`kmsconvt@tty1` имеет fallback на getty, если kmscon не стартует.

## 5. Экран входа

`install/login/login.py` — TUI на `curses`, `install/login/tty-btw-login` —
POSIX-обёртка.

Что умеет греетер:

- PAM-аутентификация через `/etc/pam.d/login`, включая faillock и
  регистрацию сессии в systemd-logind;
- список обычных пользователей (uid 1000–59999) и запоминание последнего
  успешного в `/var/lib/tty-btw/last-user`;
- выбор сессии **Rice (tty-btw)** или **Shell (fish)**;
- часы в шапке, обновление раз в минуту;
- **Reboot** и **Poweroff** через `systemctl` с подтверждением `y/N`;
- скрытый текстовый курсор и приглушённые цвета;
- fallback: при ошибке Python/TUI обёртка печатает `/etc/issue` и
  `exec /bin/login -p`.

Пароль не логируется. В `/var/log/tty-btw-login.log` пишутся только
события входа, ошибки PAM и код завершения сессии.

## 6. Fish

`config/fish/conf.d/tty-btw.fish`:

- добавляет `~/.local/bin` в `PATH`;
- задаёт `EDITOR`/`VISUAL`/`MANPAGER`;
- подключает `zoxide`;
- задаёт сокращения `btw`, `ll`, `la`, `tree`;
- задаёт двухстрочный промпт:
  ```text
  ╭─ 󰣇  user at cwd
  ╰─▸
  ```
- при `TERM=kmscon` и отсутствии `TMUX` запускает `tty-btw`;
- отключает автозапуск при `TTY_BTW_NO_AUTOSTART=1`.

SSH и обычные терминалы остаются интерактивным fish без автозапуска райза.

## 7. tmux

`config/tmux/tty-btw.conf`:

- prefix `C-a`;
- `base-index 1`, `renumber-windows on`;
- fish как `default-shell`;
- mouse, focus-events, history 50000;
- 16-цветная ANSI-палитра;
- статус-строка: сессия, prefix, дата и время;
- popup scratch-shell и список клавиш;
- splits и навигация по панелям.

| Клавиши | Действие |
| --- | --- |
| `C-a Space` | scratch-shell в popup |
| `C-a ?` | список клавиш |
| `C-a r` | перечитать конфиг |
| `C-a \|` / `C-a -` | split |
| `C-a h j k l` | переключение панелей |

## 8. Установщик

Флаги:

| Флаг | Что делает |
| --- | --- |
| `--yes`, `-y` | без подтверждений |
| `--no-tui` | без TUI |
| `--tui` | форсировать TUI |
| `--dry-run` | план без изменений |
| `--no-packages` | не ставить пакеты |
| `--no-system` | не менять `/etc` и systemd |
| `--profile NAME` | профиль палитры |
| `--keyboard LAYOUT` | раскладка |
| `--keyboard-toggle X` | переключатель |
| `--prefix PATH` | дерево установки |
| `--update` | обновить managed-клон и переустановить |
| `--reinstall` | переустановить |
| `--rollback` | откатить `current`/`previous` |
| `--uninstall` | удалить, сохранив бэкап настроек |
| `--doctor` | проверка |
| `-h`, `--help` | справка |

Шаги:

1. `prepare` — каталоги.
2. `packages` — `packages/base.txt` через `pacman -T` и `pacman -S --needed`.
3. `system` — `/etc/kmscon/kmscon.conf`, `tty-btw-login`, `/etc/issue`,
   fish login shell, `kmsconvt@tty1`, отключение getty/greetd.
4. `check` — python3/tar/tmux/fish/git.
5. `snapshot` — копия репозитория в `versions/<id>`.
6. `deploy` — `current`/`previous`, `bin/*`, tmux/fish-конфиги, settings.
7. `finalize` — `~/.local/state/tty-btw/version`.

## 9. Версии и обновление

Снапшот: `<version>-<commit>[-dirty]`, метаданные в `.tty-btw.json`.
`current` и `previous` — симлинки.

```bash
bash install/install.sh --update --yes --no-tui
bash install/install.sh --rollback
bash install/install.sh --uninstall --yes
```

`--uninstall` не удаляет пакеты и не отключает kmscon; системные изменения
остаются, потому что kmscon — часть системы. Для возврата к getty:

```bash
sudo systemctl disable kmsconvt@tty1
sudo systemctl enable getty@tty1
```

## 10. Пакеты

`packages/base.txt`:

- `kmscon`, `fontconfig`, `ttf-jetbrains-mono-nerd`;
- `tmux`, `fish`, `git`, `python`, `curl`;
- `fzf`, `fastfetch`, `btop`, `yazi`, `neovim`, `starship`, `zoxide`,
  `eza`, `bat`, `chafa`.

Только `pacman`, без AUR, без полного `pacman -Syu`. `--no-packages`
пропускает шаг.

## 11. Репозиторий

| Путь | Роль |
| --- | --- |
| `bin/tty-btw` | launcher tmux-сессии |
| `config/tmux/tty-btw.conf` | конфиг tmux |
| `config/fish/conf.d/tty-btw.fish` | fish, промпт, автозапуск |
| `config/settings.example.json` | пример настроек |
| `packages/base.txt` | пакеты |
| `install/` | установщик |
| `install/login/` | PAM-греетер и обёртка входа |
| `docs/` | документация |

Палитра, статус-бар и `bin/btw-*` пока в плане.

## 12. Дорожная карта

1. ✅ Установщик, версии, обновление/откат.
2. ✅ kmscon, fish login shell, автозапуск райза.
3. ✅ Минимальный payload: launcher, tmux, fish, промпт.
4. 🧩 Палитра и темы.
5. 🧩 Статус-бар и контроль-центр.
6. 🧩 Профили палитры `kmscon`/`vt16`/`truecolor`.

Готово: свой экран входа вместо `/bin/login` — PAM, выбор пользователя и
сессии, часы, reboot/poweroff, fallback.
