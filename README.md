# tty-btw

TTY-first райз для Arch Linux: `tmux` — это композитор, а не обычная
программа внутри рабочего стола. Здесь нет Wayland, X11 и QML. Сессии —
это рабочие пространства, окна — приложения, панели — тайлинг, popup'ы —
плавающий слой, а статус-строка — бар.

**Статус:** установщик готов и работает. Конфигурация самого райза
(tmux, fish, палитра, статус-бар) пока в разработке — установщик ставит
только свой каркас.

## Быстрый старт

Одна команда — открывает TUI-установщик:

```bash
bash -c "$(curl -fsSL https://github.com/Nathant16/tty-btw/raw/main/install/get.sh)"
```

Скриптовый режим без TUI:

```bash
bash -c "$(curl -fsSL https://github.com/Nathant16/tty-btw/raw/main/install/get.sh)" -- --yes --no-tui
```

Только посмотреть план, ничего не меняя:

```bash
bash -c "$(curl -fsSL https://github.com/Nathant16/tty-btw/raw/main/install/get.sh)" -- --dry-run
```

Локально из репозитория:

```bash
bash install/install.sh --dry-run
bash install/install.sh            # TUI
bash install/install.sh --yes --no-tui
```

Если установщик пишет, что исходники неполные или не хватает модуля,
удалите управляемый клон и запустите команду снова:

```bash
rm -rf ~/.cache/tty-btw/source
```

Если one-liner всё равно запускает старую версию (GitHub raw иногда
кэширует скрипты), клонируйте репозиторий напрямую:

```bash
d="$(mktemp -d)" && git clone --depth 1 https://github.com/Nathant16/tty-btw "$d/tty-btw" && bash "$d/tty-btw/install/install.sh"; rm -rf "$d"
```

## Что установщик делает сейчас

- Проверяет окружение: что запуск не от root, есть ли `python3` и `tar`;
  предупреждает, если ОС не Arch Linux, и если нет `tmux`, `fish` или `git`.
- Создаёт версионное дерево `~/.local/share/tty-btw`.
- Делает снапшот исходников в `versions/<версия>-<коммит>`.
- Переключает симлинки `current` и `previous`.
- Создаёт `~/.config/tty-btw/settings.json` и сохраняет выбранные
  профиль, раскладку клавиатуры и режим логина.
- Раскладывает `bin/*`, `config/tmux/tty-btw.conf` и
  `config/fish/conf.d/tty-btw.fish`, если они появятся в репозитории.
- Умеет обновляться, откатываться и удаляться с бэкапом настроек.

## Чего установщик не делает

- **Не устанавливает пакеты.** Ни `pacman`, ни другие менеджеры не
  вызываются. Список зависимостей появится отдельно и будет ставиться
  только по явному решению.
- По умолчанию не трогает `/etc`, systemd и менеджер входа.
- `greetd` настраивается только явным флагом `--enable-login`; пакеты
  `greetd` и `greetd-tuigreet` установщик не ставит.
- Не включает Wayland/X11-приложения и не добавляет GUI-зависимости.

## Профили

Профиль определяет, как райз будет работать с цветом и шрифтами:

| Профиль | Для чего |
| --- | --- |
| `vt16` | обычная консоль ядра (Linux VT), 16 ANSI-цветов, максимум совместимости |
| `kmscon` | userspace-консоль с truecolor, Nerd Font и мышью, но всё ещё без Wayland/X11 |
| `truecolor` | текущий терминал или SSH с поддержкой 24-битного цвета |

Сейчас профиль только сохраняется в `settings.json`; сам райз начнёт его
использовать, когда появится палитра и конфиги приложений.

## greetd (опционально)

Для TTY-логина используется `greetd` + `tuigreet`. Пакеты
`greetd` и `greetd-tuigreet` нужно поставить самостоятельно — установщик
их не устанавливает.

```bash
# включить greetd в автозагрузку и запускать tty-btw после входа
bash install/install.sh --enable-login

# если launcher ещё не появился, можно указать свою команду
bash install/install.sh --enable-login --login-command 'bash -l'

# если сейчас включён SDDM/GDM/LightDM, нужно разрешить его отключить
bash install/install.sh --enable-login --replace-display-manager

# отключить greetd и вернуть предыдущий менеджер входа
bash install/install.sh --disable-login
```

Что делает `--enable-login`:

- проверяет, что `greetd` и `tuigreet` уже установлены;
- пишет `/etc/greetd/config.toml` с командой входа;
- сохраняет предыдущий конфиг в `config.toml.tty-btw.bak`;
- запоминает текущий менеджер входа в
  `~/.local/state/tty-btw/login.json`;
- включает `greetd.service` на следующий boot и отключает старый DM,
  **не останавливая текущую сессию**;
- сам greetd сейчас не запускает — это произойдёт после перезагрузки или
  ручного `sudo systemctl start greetd.service`.

Автологин без пароля не включается по умолчанию. Он будет отдельной
опцией `[initial_session]` в конфиге greetd.

## Документация

- [docs/configuration.md](docs/configuration.md) — полный разбор
  конфигурации: все пути, настройки, флаги установщика, жизненный цикл
  версий и план конфигов райза.

## Лицензия

AGPL-3.0. См. [LICENSE](LICENSE) и [CREDITS.md](CREDITS.md).
