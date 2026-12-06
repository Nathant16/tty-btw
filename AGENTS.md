# tty-btw agent notes

- This is a TTY-first rice. Do not add Wayland, X11 or QML requirements.
- `tmux` is the compositor: sessions are workspaces, windows are apps, panes
  are tiling, popups are the floating layer, and the status line is the bar.
- The installer was copied from Selion but only the installer. Do not import
  Selion's compositor configs, `src/`, wallpapers or daemons.
- The installer must not install packages. Package management is a separate,
  explicit decision; keep `pacman`, `dnf`, `apt` and friends out of the
  install path until the user asks for it.
- The install tree is versioned: `current` and `previous` are symlinks under
  `~/.local/share/tty-btw`. `bin/*` links go through `current`.
- Never overwrite `~/.config/tty-btw/settings.json` during update; merge
  defaults into it instead.
- The installer writes only to XDG user directories. Do not touch `/etc`,
  systemd units or the login manager without an explicit opt-in.
- Keep the palette pipeline dependency-free outside `python3`; do not add
  runtime Python packages.
- The project is AGPL-3.0 because it reuses the Selion installer; keep the
  licence and credits intact.
- Bump `version.txt` for releases. The snapshot id is version + git commit.
