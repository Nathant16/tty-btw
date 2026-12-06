# tty-btw agent notes

- This is a TTY-first rice. Do not add Wayland, X11 or QML requirements.
- `tmux` is the compositor: sessions are workspaces, windows are apps, panes
  are tiling, popups are the floating layer, and the status line is the bar.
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
- The installer writes only to XDG user directories by default. Do not touch
  `/etc`, systemd units or the login manager without an explicit opt-in
  (`--enable-login`).
- Keep the palette pipeline dependency-free outside `python3`; do not add
  runtime Python packages.
- The project is AGPL-3.0 because it reuses the Selion installer; keep the
  licence and credits intact.
- Bump `version.txt` for releases. The snapshot id is version + git commit.
