# tty-btw

A TTY-first rice for Arch Linux: `tmux` is the compositor, there is no
Wayland and no X11.

**Status:** early development. The repository currently contains the installer
foundation, ported from [Selion](https://github.com/Nathant16/Selion-dots).
The rice payload comes next.

## Installer

The installer is Arch-first and **does not install packages**. It builds a
versioned tree under `~/.local/share/tty-btw`, deploys user configs and writes
`~/.config/tty-btw/settings.json`.

One-line install (opens the TUI on a terminal):

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/Nathant16/tty-btw/main/install/get.sh)"
```

Scripted one-liner:

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/Nathant16/tty-btw/main/install/get.sh)" -- --yes --no-tui
```

From a local checkout:

```bash
# see what would happen
bash install/install.sh --dry-run

# TUI on a terminal
bash install/install.sh

# scripted
bash install/install.sh --yes --no-tui --profile vt16

# update / rollback / uninstall
bash install/install.sh --update --yes --no-tui
bash install/install.sh --rollback
bash install/install.sh --uninstall --yes
```

Profiles: `vt16`, `kmscon`, `truecolor`. They are stored as preferences for
now; the rice will consume them later.

## Licence

AGPL-3.0. See [LICENSE](LICENSE) and [CREDITS.md](CREDITS.md).
