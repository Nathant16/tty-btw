# Конфигурация tty-btw

Документ описывает текущую kmscon-архитектуру, пути, настройки и жизненный
цикл установки.

## 1. Архитектура

```
kmscon (tty1, Nerd Font)
  -> /bin/login
  -> fish (login shell)
  -> tty-btw
  -> tmux (сессии, окна, панели, popup'ы)
```

- `kmscon` — userspace-консоль на DRM/KMS; заменяет kernel VT и getty на
  tty1, умеет TTF/Nerd Font, XKB-раскладки, мышь и scrollback.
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
| `/etc/issue` | цветной логотип на экране входа kmscon |
| `/etc/issue.tty-btw.bak` | бэкап старого issue |

Установщик пишет в XDG-каталоги и в `/etc/kmscon`; других системных файлов
по умолчанию не трогает. `--no-system` пропускает системные изменения.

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
xkb-model=pc105
xkb-layout=us,ru
xkb-options=grp:alt_shift_toggle
mouse
sb-size=10000
```

Экран входа оформлен через `/etc/issue`: крупный цветной логотип tty-btw
выводится перед `login:`.

Установщик:

- ставит `kmscon`, `fontconfig` и `ttf-jetbrains-mono-nerd`;
- сохраняет старый конфиг в `kmscon.conf.tty-btw.bak` и старый issue в
  `issue.tty-btw.bak`;
- отключает `getty@tty1` и включает `kmsconvt@tty1`;
- если был включён старый `greetd`, отключает его;
- меняет логин-шелл пользователя на `fish`.

`kmsconvt@tty1` имеет fallback на getty, если kmscon не стартует.

## 5. Fish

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

## 6. tmux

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

## 7. Установщик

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
3. `system` — `/etc/kmscon/kmscon.conf`, `/etc/issue`, fish login shell,
   `kmsconvt@tty1`, отключение getty/greetd.
4. `check` — python3/tar/tmux/fish/git.
5. `snapshot` — копия репозитория в `versions/<id>`.
6. `deploy` — `current`/`previous`, `bin/*`, tmux/fish-конфиги, settings.
7. `finalize` — `~/.local/state/tty-btw/version`.

## 8. Версии и обновление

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

## 9. Пакеты

`packages/base.txt`:

- `kmscon`, `fontconfig`, `ttf-jetbrains-mono-nerd`;
- `tmux`, `fish`, `git`, `python`, `curl`;
- `fzf`, `fastfetch`, `btop`, `yazi`, `neovim`, `starship`, `zoxide`,
  `eza`, `bat`, `chafa`.

Только `pacman`, без AUR, без полного `pacman -Syu`. `--no-packages`
пропускает шаг.

## 10. Репозиторий

| Путь | Роль |
| --- | --- |
| `bin/tty-btw` | launcher tmux-сессии |
| `config/tmux/tty-btw.conf` | конфиг tmux |
| `config/fish/conf.d/tty-btw.fish` | fish, промпт, автозапуск |
| `config/settings.example.json` | пример настроек |
| `packages/base.txt` | пакеты |
| `install/` | установщик |
| `docs/` | документация |

Палитра, статус-бар и `bin/btw-*` пока в плане.

## 11. Дорожная карта

1. ✅ Установщик, версии, обновление/откат.
2. ✅ kmscon, fish login shell, автозапуск райза.
3. ✅ Минимальный payload: launcher, tmux, fish, промпт.
4. 🧩 Палитра и темы.
5. 🧩 Статус-бар и контроль-центр.
6. 🧩 Профили палитры `kmscon`/`vt16`/`truecolor`.
