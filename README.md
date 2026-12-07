# tty-btw

TTY-first райз для Arch Linux. `kmscon` — системная консоль, `tmux` —
композитор: сессии это рабочие пространства, окна — приложения, панели —
тайлинг, popup'ы — плавающий слой, статус-строка — бар. Никакого Wayland,
X11 и QML.

## Как это работает

1. `kmscon` стартует на tty1 вместо getty и рисует настоящий Nerd Font.
2. `kmscon` запускает `tty-btw-login` — свой экран входа в стиле greetd
   с PAM, выбором пользователя и сессии, часами и reboot/poweroff.
3. Выбранная сессия Rice запускает `tty-btw`, Shell — `fish`; при сбое
   greeter откатывается на `/etc/issue` и `/bin/login`.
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
**Finish**. Reboot перезагружает систему через systemd. Finish применяет
консоль: установщик сам перезапускает `kmsconvt@tty1`, и новый экран входа
появляется сразу, без reboot. Отключить это можно флагом `--no-restart`.

## Что делает установщик

- Ставит пакеты из `packages/base.txt`: `kmscon`, `tmux`, `fish`, TUI-утилиты
  и JetBrainsMono Nerd Font.
- Проверяет, что запуск не от root; предупреждает, если ОС не Arch.
- Настраивает `/etc/kmscon/kmscon.conf` (шрифт, размер, XKB-раскладка,
  приглушённая палитра, `no-blink`) с бэкапом.
- Ставит `tty-btw-login`: PAM-экран входа с пользователем, паролем,
  сессией, часами и reboot/poweroff.
- Перезапускает `kmsconvt@tty1` после установки, чтобы конфиг и greeter
  применились сразу (отключается `--no-restart`).
- Ставит стилизованный `/etc/issue` как fallback: цветной логотип tty-btw,
  старый файл — в `issue.tty-btw.bak`.
- Делает `fish` логин-шеллом пользователя.
- Отключает `getty@tty1`, включает `kmsconvt@tty1`; если был включён
  `greetd` от старой версии — отключает его.
- Создаёт версионное дерево `~/.local/share/tty-btw` со снапшотами.
- Раскладывает `tty-btw`, `btw-*` (панель, лаунчер, control center),
  tmux- и fish-конфиги, создаёт ссылки в `~/.local/bin`.
- Умеет обновляться, откатываться и удаляться с бэкапом настроек.

Для тестов есть `--no-packages` (не ставить пакеты) и `--no-system`
(не менять `/etc` и systemd).

## Экран входа

`tty-btw-login` — небольшой TUI на Python поверх `curses`, запускаемый
kmscon вместо `/bin/login`. Он умеет всё основное, что делает greetd:

- PAM-аутентификация через `/etc/pam.d/login` (faillock, systemd-сессия);
- список пользователей и запоминание последнего (стрелки, Tab);
- выбор сессии: **Rice (tty-btw)** или **Shell (fish)**;
- часы в шапке;
- **Reboot** и **Poweroff** с подтверждением `y/N`;
- палитра приглушена, курсор не мигает.

Если TUI не запустился, обёртка печатает `/etc/issue` и запускает обычный
`/bin/login`. Лог входа: `/var/log/tty-btw-login.log`.

## Окружение

tmux — это композитор, аналог Hyprland в TTY:

- **рабочие столы** — tmux-сессии: `Alt+1..9`, `C-a w` — обзор;
- **панель** — слева рабочие столы, по центру время, справа CPU%, RAM%,
  активная раскладка (`US`/`RU`) и батарея; смена стола/раскладки
  обновляет её сразу, часы и статистика — раз в секунду;
- **лаунчер** — `C-a Space`: Shell, Files, Editor, Monitor, Fetch, Discord,
  Telegram, Web (browsh) и ваши приложения из `~/.config/tty-btw/apps.tsv`;
  `C-a F9` открывает тот же лаунчер сразу в новой панели;
- **control center** — `C-a C`: информация, reload, detach, reboot/poweroff;
- **floating layer** — popup'ы: лаунчер, control center, scratch shell
  (`C-a t`), помощь (`C-a ?`);
- **тайлинг** — `C-a |` / `C-a -`, навигация `C-a h j k l`, resize
  `C-a H J K L`, zoom `C-a z`. Два приложения на одном столе — это две
  панели: `C-a |` или `C-a F9`. Окна tmux всегда занимают весь экран; бок о бок
  живут именно панели.

Работает и в русской раскладке: у основных действий есть кириллические
алиасы, а `Ctrl+Space` — запасной префикс, если `C-a` не проходит. Для
панелей и split'ов есть стрелки и `F7`/`F8`.

Пиксельных обоев и анимаций здесь нет — это честный TTY. Но рабочий процесс
близок к тайловому композитору.

## Запуск

```bash
tty-btw
```

Префикс tmux — `C-a`:

| Клавиши | Действие |
| --- | --- |
| `Alt+1..9` | переключить / создать рабочий стол |
| `C-a Space` | лаунчер |
| `C-a F9` | лаунчер сразу в новой панели |
| `C-a C` | control center |
| `C-a t` | scratch-shell в popup |
| `C-a w` | обзор рабочих столов |
| `C-a ?` | помощь по клавишам |
| `C-a r` | перечитать конфиг tmux |
| `C-a \|` / `C-a -` | разделить панель |
| `C-a h j k l` | переключение панелей |
| `C-a H J K L` | изменить размер панели |
| `C-a z` | zoom панели |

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
Ядро не использует AUR; Discord/Telegram/браузер вынесены в явный opt-in
extras ниже.

## Дополнительно (AUR)

В AUR есть то, чего нет в official-репозиториях:

```bash
bash install/extras.sh --yes
```

Скрипт собирает и ставит:

| Приложение | Что это | Ограничение |
| --- | --- | --- |
| `discordo-git` | Discord TUI, максимально похожий интерфейс | только текст, без микрофона и голоса |
| `telegramtui` | Telegram TUI в стиле lazygit | только текст |
| `browsh` + `firefox` | браузер, рисующий сайты блоками/ASCII | не пиксельная графика |

Это единственное место, где проект использует AUR. Сборка `telegram-tdlib`
занимает заметное время и место. Без этого скрипта ядро остаётся строго на
official-пакетах.

## Документация

- [docs/configuration.md](docs/configuration.md) — пути, настройки, флаги,
  жизненный цикл версий и конфигурация kmscon/tmux/fish.

## Лицензия

AGPL-3.0. См. [LICENSE](LICENSE) и [CREDITS.md](CREDITS.md).
