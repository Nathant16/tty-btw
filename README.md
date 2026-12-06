# tty-btw

TTY-first райз для Arch Linux. `kmscon` — системная консоль, `tmux` —
композитор: сессии это рабочие пространства, окна — приложения, панели —
тайлинг, popup'ы — плавающий слой, статус-строка — бар. Никакого Wayland,
X11 и QML.

## Как это работает

1. `kmscon` стартует на tty1 вместо getty и рисует настоящий Nerd Font.
2. `kmscon` запускает `/bin/login`; логин-шелл — `fish`.
3. Fish при `TERM=kmscon` автоматически запускает `tty-btw`.
4. `tty-btw` стартует или подключает tmux-сессию `main`.

## Быстрый старт

На голом Arch нужен транспорт для загрузки установщика:

```bash
sudo pacman -S --needed git curl
```

Дальше одна команда:

```bash
bash -c "$(curl -fsSL https://github.com/Nathant16/tty-btw/raw/main/install/get.sh)"
```

Скриптовый режим:

```bash
bash -c "$(curl -fsSL https://github.com/Nathant16/tty-btw/raw/main/install/get.sh)" -- --yes --no-tui
```

Только план:

```bash
bash -c "$(curl -fsSL https://github.com/Nathant16/tty-btw/raw/main/install/get.sh)" -- --dry-run
```

Локально из репозитория:

```bash
bash install/install.sh --dry-run
bash install/install.sh
bash install/install.sh --yes --no-tui
```

После установки TUI показывает Summary с кнопками **Reboot now** и
**Exit to shell**. Reboot перезагружает систему через systemd.

## Что делает установщик

- Ставит пакеты из `packages/base.txt`: `kmscon`, `tmux`, `fish`, TUI-утилиты
  и JetBrainsMono Nerd Font.
- Проверяет, что запуск не от root; предупреждает, если ОС не Arch.
- Настраивает `/etc/kmscon/kmscon.conf` (шрифт, размер, XKB-раскладка,
  палитра) с бэкапом.
- Ставит стилизованный `/etc/issue`: цветной логотип tty-btw на экране
  входа kmscon, старый файл — в `issue.tty-btw.bak`.
- Делает `fish` логин-шеллом пользователя.
- Отключает `getty@tty1`, включает `kmsconvt@tty1`; если был включён
  `greetd` от старой версии — отключает его.
- Создаёт версионное дерево `~/.local/share/tty-btw` со снапшотами.
- Раскладывает `tty-btw`, tmux- и fish-конфиги, создаёт ссылки в
  `~/.local/bin`.
- Умеет обновляться, откатываться и удаляться с бэкапом настроек.

Для тестов есть `--no-packages` (не ставить пакеты) и `--no-system`
(не менять `/etc` и systemd).

## Запуск

```bash
tty-btw
```

Префикс tmux — `C-a`:

| Клавиши | Действие |
| --- | --- |
| `C-a Space` | scratch-shell в popup |
| `C-a ?` | список клавиш |
| `C-a r` | перечитать конфиг tmux |
| `C-a \|` / `C-a -` | разделить панель |
| `C-a h j k l` | переключение панелей |

Промпт fish:

```text
╭─ 󰣇  Nathant at ~/проект
╰─▸
```

Символы рисует kmscon через JetBrainsMono Nerd Font, поэтому они работают
и в чистой консоли.

## Пакеты

Установщик ставит только список из `packages/base.txt`, использует только
`pacman` и не делает полный `pacman -Syu`. `--no-packages` пропускает шаг.
AUR и сторонние репозитории не используются.

## Документация

- [docs/configuration.md](docs/configuration.md) — пути, настройки, флаги,
  жизненный цикл версий и конфигурация kmscon/tmux/fish.

## Лицензия

AGPL-3.0. См. [LICENSE](LICENSE) и [CREDITS.md](CREDITS.md).
