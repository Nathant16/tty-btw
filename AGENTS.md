# tty-btw agent notes

## What we are building

TTY-first rice for Arch Linux. `tmux` is the compositor: sessions are
workspaces, windows are apps, panes are tiling, popups are the floating
layer, and the status line is the bar. No Wayland, X11 or QML.

Current milestone: **minimal payload is implemented** — `bin/tty-btw`, a
tmux config and a fish config. Next: palette/themes, then status line and
helpers.

Roadmap:

1. ✅ installer: packages, snapshots, settings, greetd opt-in.
2. ✅ minimal payload: launcher, tmux, fish.
3. 🧩 palette engine and themes.
4. 🧩 status line, launcher, control centre.
5. 🧩 profiles `vt16` / `kmscon` / `truecolor`.
6. 🧩 optional autologin and richer greetd theming.

## Rules

- Do not add Wayland, X11 or QML requirements.
- The installer was copied from Selion but only the installer. Do not import
  Selion's compositor configs, `src/`, wallpapers or daemons.
- The installer installs packages only from `packages/base.txt` and, for
  `--enable-login`, `packages/greetd.txt`. Use `pacman` only; no AUR or
  third-party repositories and no full `pacman -Syu` upgrade. `--no-packages`
  must skip the package step completely.
- The install tree is versioned: `current` and `previous` are symlinks under
  `~/.local/share/tty-btw`. `bin/*` links go through `current`.
- Never overwrite `~/.config/tty-btw/settings.json` during update; merge
  defaults into it instead.
- The installer owns `/etc/vconsole.conf` (console font, backup
  `vconsole.conf.tty-btw.bak`) and, only with `--enable-login`,
  `/etc/greetd/config.toml` plus `greetd.service`. All system changes must be
  idempotent, backed up and reapplied by `--update`; `--no-system` skips them
  for tests and CI.
- Treat the target as a **bare Arch install**. `--update` must converge it to
  the rice — packages, payload, fonts and system config — without manual
  repair steps. Do not design around the current laptop state.
- Keep the palette pipeline dependency-free outside `python3`; do not add
  runtime Python packages.
- The project is AGPL-3.0 because it reuses the Selion installer; keep the
  licence and credits intact.
- Bump `version.txt` for releases. The snapshot id is version + git commit.
- Never commit passwords, tokens or private keys. `AGENTS.md` is public.

## How we work

- Development happens in the repo on the desktop. Do **not** install
  packages or modify the desktop system while working on the rice.
- Test installer and runtime behaviour on the test laptop, preferably in a
  temporary HOME/XDG tree. System-level changes on the laptop are allowed when
  testing the installer; use fake `/etc` and `--no-system` for unit tests.
- Before pushing: run shell syntax checks, Python compile, and the tests in
  `tests/`. CI also runs an isolated install/uninstall smoke test.
- Small focused commits on `main`; push after CI-relevant changes.

## Test laptop

- SSH: `Nathant@192.168.88.22`, port `22`.
- Key auth is configured with the local key `~/.ssh/id_ed25519`.
- Password fallback: the untracked, git-excluded `.agents.local.md` in the
  repo root stores `SSH_HOST`, `SSH_PORT` and `SSH_PASSWORD`. Never commit
  it; passwords do not belong in this public file. Use:

  ```bash
  set -a; . ./.agents.local.md; set +a
  SSHPASS="$SSH_PASSWORD" sshpass -e ssh "$SSH_HOST"
  ```
- OS: Arch Linux, hostname `archlinux`.
- Current state: `greetd` + `tuigreet` enabled on VT1; tty-btw `0.2.0`
  (`0.2.0-547ac2d`) with the minimal payload is installed; greetd launches
  `~/.local/share/tty-btw/current/bin/tty-btw`; `tmux` and `fish` are
  installed; `/etc/vconsole.conf` sets `FONT=tty-btw-16` with
  `vconsole.conf.tty-btw.bak`; `kmscon` is not installed.
- The launcher was tested on the laptop with `TERM=linux` and
  `TERM=xterm-256color`; tmux starts, the config loads, and the prefix is
  `C-a`.
- tmux uses fish as `default-shell`. The console font `tty-btw-16` is built
  from Terminus + JetBrainsMono Nerd Font and contains the prompt glyphs,
  Cyrillic, `╭`, `╰`, `λ`, `▸` and the Arch icon `U+F303`. The kernel VT
  limit is 256 glyphs; keep the builder within that.

Useful commands:

```bash
ssh Nathant@192.168.88.22
git clone --depth 1 https://github.com/Nathant16/tty-btw /tmp/tty-btw-test
```

Test install in a temporary HOME:

```bash
H="$(mktemp -d)"
HOME="$H" \
XDG_CONFIG_HOME="$H/.config" \
XDG_STATE_HOME="$H/.local/state" \
XDG_DATA_HOME="$H/.local/share" \
XDG_CACHE_HOME="$H/.cache" \
bash /tmp/tty-btw-test/install/install.sh --yes --no-tui --no-packages
```
