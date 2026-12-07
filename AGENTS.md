# tty-btw agent notes

## What we are building

TTY-first rice for Arch Linux. `kmscon` is the system console, `tmux` is the
compositor: sessions are workspaces, windows are apps, panes are tiling,
popups are the floating layer, and the status line is the bar. No Wayland,
X11 or QML.

Boot path:

```
kmscon -> /bin/login -> fish -> tty-btw -> tmux
```

Roadmap:

1. ✅ installer, snapshots, update/rollback.
2. ✅ kmscon, fish login shell, rice autostart.
3. ✅ minimal payload: launcher, tmux, fish prompt.
4. 🧩 palette engine and themes.
5. 🧩 status line, launcher, control centre.
6. 🧩 palette profiles `kmscon` / `vt16` / `truecolor`.

## Rules

- Do not add Wayland, X11 or QML requirements.
- Do not reintroduce PSF console fonts, Terminus or custom font binaries;
  kmscon renders `ttf-jetbrains-mono-nerd` directly.
- Do not reintroduce greetd/tuigreet. kmscon owns tty1; old greetd is
  disabled if found.
- The installer installs packages only from `packages/base.txt` via `pacman`.
  No AUR, no third-party repositories, no full `pacman -Syu`.
  `--no-packages` and `--no-system` must skip their steps completely.
- The core stays official-pacman-only. AUR is allowed only through the explicit
  opt-in `install/extras.sh`, which builds `discordo-git`, `browsh` and
  `telegramtui`/`telegram-tdlib`. Never run extras by default; keep the warning
  that Discord/Telegram are text-only and browsh is block/ASCII, not pixels.
- Treat the target as a **bare Arch install**. The installer must converge
  packages, kmscon, fish login shell, payload and systemd state without manual
  repair.
- The install tree is versioned: `current` and `previous` are symlinks under
  `~/.local/share/tty-btw`. `bin/*` links go through `current`.
- Never overwrite `~/.config/tty-btw/settings.json` during update; merge
  defaults into it instead.
- System changes are owned by the installer: `/etc/kmscon/kmscon.conf`
  (backup `.tty-btw.bak`), `/etc/issue` (backup `.tty-btw.bak`),
  `/usr/local/bin/tty-btw-login`, `/usr/local/lib/tty-btw/login.py`,
  `/usr/local/lib/tty-btw/layout_notify.py`,
  `/etc/systemd/system/tty-btw-layout.service`, fish login shell,
  `kmsconvt@tty1`, getty/greetd state.
- Login is owned by `install/login`: kmscon runs `tty-btw-login`, which runs
  the PAM TUI and falls back to `/etc/issue` + `/bin/login`. Never log
  passwords; authenticate only through PAM.
- The active layout watcher `install/layout/layout_notify.py` reads evdev only
  to count Alt/Shift (or the configured toggle) and writes
  `/run/tty-btw/layout`. It must never log key contents; keep it root-only and
  non-grabbing.
- The installer applies console changes with `kmsconvt@tty1` restart (unless
  `--no-restart`) and reloads the running tmux config when inside tmux. Keep
  the environment dependency-free apart from the packages in
  `packages/base.txt`; workspaces are `main` + `ws2..ws9`.
- Keep the palette pipeline dependency-free outside `python3`; do not add
  runtime Python packages.
- The project is AGPL-3.0 because it reuses the Selion installer; keep the
  licence and credits intact.
- Never commit passwords, tokens or private keys. `AGENTS.md` is public.

## How we work

- Development happens in the repo on the desktop. Do **not** install packages
  or modify the desktop system while working on the rice.
- Test installer and runtime behaviour on the test laptop, preferably in a
  temporary HOME/XDG tree. System-level changes on the laptop are allowed when
  testing the installer; use fake `/etc` and `--no-system` for unit tests.
- The laptop was reinstalled with a clean Arch and the kmscon installer was
  tested end-to-end. Keep the installer converging from a bare Arch.
- Before pushing: run shell syntax checks, Python compile, fish syntax and the
  tests in `tests/`. CI also runs an isolated install/uninstall smoke test.
- Small focused commits on `main`; push after CI-relevant changes.

## Test laptop

- SSH: `Nathant@192.168.88.22`, port `22`.
- Key auth uses `~/.ssh/id_ed25519`; re-add it after the Arch reinstall.
- Password fallback: untracked, git-excluded `.agents.local.md` in the repo
  root stores `SSH_HOST`, `SSH_PORT`, `SSH_PASSWORD`. Never commit it.

  ```bash
  set -a; . ./.agents.local.md; set +a
  SSHPASS="$SSH_PASSWORD" sshpass -e ssh "$SSH_HOST"
  ```

- Current tested state: Arch reinstalled; kmscon `10.1.0` active on tty1;
  `getty@tty1` inactive; fish login shell; tty-btw `0.6.3-e7d2c91`;
  kmscon font size 24 (cell 11x24, terminal 174x45 on the laptop); the login
  logo is the equal-width `TTY BTW` artwork shared by the TUI and `/etc/issue`;
  `kmsconvt@tty1` enabled; custom PAM greeter `tty-btw-login` active with a
  muted palette and `no-blink`; Rice and Shell sessions, last-user,
  reboot/poweroff (fake systemctl) and kmscon respawn were tested; no greetd.
  `/etc/issue` is the fallback logo; `/etc/issue.tty-btw.bak` is kept.
  TTY environment tested on tty1 and in an attached tmux client: workspaces
  `Alt+1..9`, full-width panel (workspaces left, clock centred, CPU/RAM/
  configured layout/battery right), launcher, control center and greeter
  return. The panel shows the configured `US/RU` pair because kmscon does not
  expose the active XKB group; window list is intentionally hidden. The installer restarts `kmsconvt@tty1` and
  reloads a running tmux server immediately; `--no-restart` skips the
  restart. Layout-safe bindings use arrows, `F1..F8`, Cyrillic aliases and
  the alternate `Ctrl+Space` prefix; status hooks refresh the bar on
  session changes. Bug-fix pass: workspace detection uses the active pane,
  status refreshes on session changes, ASCII workspace markers, workspace
  menu includes empty desks, help pages by terminal size, CPU sampled
  locally, power actions confirm, and a layout-safe key set.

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
bash /tmp/tty-btw-test/install/install.sh --yes --no-tui --no-packages --no-system
```
