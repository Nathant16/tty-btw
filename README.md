# tty-btw

TTY-first райз для Arch Linux: `tmux` — это композитор, а не обычная
программа внутри рабочего стола. Здесь нет Wayland, X11 и QML. Сессии —
это рабочие пространства, окна — приложения, панели — тайлинг, popup'ы —
плавающий слой, а статус-строка — бар.

**Статус:** установщик и минимальный payload готовы. Установщик ставит
пакеты из `packages/base.txt`, раскладывает версионное дерево, запускатор
`tty-btw`, tmux-конфиг и fish-конфиг. Палитра, статус-бар и остальные
части райза — следующие шаги.

## Быстрый старт

Одна команда — открывает TUI-установщик:

```bash
bash -c "$(curl -fsSL https://github.com/Nathant16/tty-btw/raw/main/install/get.sh)"
```

Скриптовый режим без TUI:

```bash
bash -c "$(curl -fsSL https://github.com/Nathant16/tty-btw/raw/main/install/get.sh)" -- --yes --no-tui
```

Без установки пакетов (например, на не-Arch или для проверки):

```bash
bash install/install.sh --yes --no-tui --no-packages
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

- Ставит пакеты из `packages/base.txt` через `pacman`; при
  `--enable-login` добавляет `packages/greetd.txt`. Список можно править.
- Устанавливает шрифт консоли `tty-btw-16` — PSF из Terminus и
  JetBrainsMono Nerd Font: ASCII, кириллица, рамки, `λ`, `▸` и иконка Arch.
- Настраивает `/etc/vconsole.conf` (`FONT=tty-btw-16`) с бэкапом
  `vconsole.conf.tty-btw.bak`.
- Если greetd уже был включён, `--update` заново применяет его конфиг,
  чтобы команда входа указывала на актуальный `current/bin/tty-btw`.
- Проверяет окружение: что запуск не от root, есть ли `python3` и `tar`;
  предупреждает, если ОС не Arch Linux.
- Создаёт версионное дерево `~/.local/share/tty-btw`.
- Делает снапшот исходников в `versions/<версия>-<коммит>`.
- Переключает симлинки `current` и `previous`.
- Создаёт `~/.config/tty-btw/settings.json` и сохраняет выбранные
  профиль, раскладку клавиатуры и режим логина.
- Раскладывает `bin/tty-btw`, `config/tmux/tty-btw.conf` и
  `config/fish/conf.d/tty-btw.fish`, создаёт ссылки в `~/.local/bin`.
- Умеет обновляться, откатываться и удаляться с бэкапом настроек.

## Пакеты

- Установщик ставит только то, что перечислено в `packages/base.txt` и,
  для `--enable-login`, в `packages/greetd.txt`.
- Никаких AUR-пакетов, `yay`/`paru` и сторонних репозиториев.
- Полное обновление системы (`pacman -Syu`) не выполняется: только
  недостающие пакеты из списков.
- `--no-packages` полностью пропускает шаг установки пакетов.

## Чего установщик не делает

- Не настраивает `/etc` вне `/etc/vconsole.conf` и `/etc/greetd` (последний —
  только с `--enable-login`).
- Не включает Wayland/X11-приложения и не добавляет GUI-зависимости.
- Не выполняет полный апгрейд системы и не удаляет пакеты.

Для тестов и CI есть `--no-system` — он пропускает изменения `/etc`.

## Обновление как установка на голый Arch

`--update` должен доводить чистую систему до райза: поставить пакеты,
разложить payload, настроить шрифт консоли и повторно применить greetd,
если он уже был включён. Никаких ручных «починок» ноутбука в сценарии
обновления быть не должно.

## Запуск

После установки:

```bash
tty-btw
```

Это стартует или подключает tmux-сессию `main`. Внутри tmux префикс
`C-a`:

| Клавиши | Действие |
| --- | --- |
| `C-a Space` | scratch-shell во всплывающем окне |
| `C-a ?` | список клавиш |
| `C-a r` | перечитать конфиг tmux |
| `C-a \|` / `C-a -` | разделить панель по горизонтали / вертикали |
| `C-a h j k l` | переключение панелей |

`tty-btw doctor` проверяет tmux, конфиг и fish.

Новые окна и панели tmux запускают fish. Промпт оформлен в две строки:

```text
╭─ 󰣇  Nathant at ~/проект
╰─▸
```

Цвета — 16 ANSI, шрифт — собранный `tty-btw-16`, поэтому промпт работает
и в консоли ядра.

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

Для TTY-логина используется `greetd` + `tuigreet`. Установщик поставит
их из `packages/greetd.txt`, но только с флагом `--enable-login`.

```bash
# поставить greetd/tuigreet и включить вход через них
bash install/install.sh --enable-login

# если launcher ещё не появился, можно указать свою команду
bash install/install.sh --enable-login --login-command 'bash -l'

# если сейчас включён SDDM/GDM/LightDM, нужно разрешить его отключить
bash install/install.sh --enable-login --replace-display-manager

# отключить greetd и вернуть предыдущий менеджер входа
bash install/install.sh --disable-login
```

Что делает `--enable-login`:

- ставит `greetd` и `greetd-tuigreet` из `packages/greetd.txt`;
- проверяет, что бинарники `greetd` и `tuigreet` на месте;
- пишет `/etc/greetd/config.toml` с командой входа;
- сохраняет предыдущий конфиг в `config.toml.tty-btw.bak`;
- запоминает текущий менеджер входа в
  `~/.local/state/tty-btw/login.json`;
- включает `greetd.service` на следующий boot и отключает старый DM,
  **не останавливая текущую сессию**;
- сам greetd сейчас не запускает — это произойдёт после перезагрузки или
  ручного `sudo systemctl start greetd.service`.

Когда `bin/tty-btw` установлен, повторный `--enable-login` без
`--login-command` настроит greetd на запуск самого райза.

Автологин без пароля не включается по умолчанию. Он будет отдельной
опцией `[initial_session]` в конфиге greetd.

## Документация

- [docs/configuration.md](docs/configuration.md) — полный разбор
  конфигурации: все пути, настройки, флаги установщика, жизненный цикл
  версий и план конфигов райза.

## Лицензия

AGPL-3.0. См. [LICENSE](LICENSE) и [CREDITS.md](CREDITS.md).
