# Desktop environments

An environment is a compositor plus a shell. `sway-dux` is the reference.

```toml
# ../desktop-nix-host/hosts/<host>/host.toml, above the first table
environments = ["sway-dux", "niri-dux"]
defaultEnvironment = "sway-dux" # optional when only one is listed
```

With no declaration the host gets `sway-dux`. The older `[desktop]` table still
works; do not use both. `make environments` and `install.sh --environment` write
these keys.

## Status

| Environment | Status                                                     |
| ----------- | ---------------------------------------------------------- |
| `sway-dux`  | Reference, unchanged                                       |
| `niri-dux`  | Parity below; runtime behaviour needs the manual checklist |
| `sway-gpui` | Experimental, not at parity (local Sway patch)             |
| `niri-gpui` | Experimental, not at parity                                |

`dux` and `gpui` cannot be listed together. GPUI sessions run Dux in the
background for the Bitwarden SSH agent used by SOPS and Git, and both shells
would read the same `~/.config/dms/settings.json`.

## Parity matrix

| Area                                             | sway-dux                                     | niri-dux                                             | gpui (both compositors) |
| ------------------------------------------------ | -------------------------------------------- | ---------------------------------------------------- | ----------------------- |
| Modifiers, XKB, numlock, touchpad                | reference                                    | Caps is Ctrl/Esc on remapped keyboards               | follows compositor      |
| Focus, move, close, fullscreen                   | containers                                   | Ctrl+Shift+HJKL; Ctrl+AltGr+Shift+HJKL; Ctrl+Alt+X/V | follows compositor      |
| Workspaces 1-10                                  | numbered                                     | Ctrl+Alt+QWERT / ASDFG; add Shift to move a column   | follows compositor      |
| `Ctrl+Tab`, move without following               | yes                                          | Ctrl+Alt+Tab                                         | follows compositor      |
| Column width and maximize                        | resize mode, h/j/k/l                         | Ctrl+Alt+U cycles width; Ctrl+Alt+Z maximises        | follows compositor      |
| `Mod5+B`, `Mod5+S`                               | split layout                                 | Ctrl+Alt+B/C: tabbed, consume or expel               | follows compositor      |
| `Ctrl+Shift+F`                                   | float 400x225 at 1500,800                    | Ctrl+Alt+Shift+V, by script                          | follows compositor      |
| `Ctrl+Mod5+R`                                    | reload                                       | Ctrl+Alt+Shift+X                                     | follows compositor      |
| Mirror `Ctrl+M`, `Ctrl+E`                        | wl-present                                   | Ctrl+Alt+Y; add Shift to stop                        | follows compositor      |
| Launcher `Ctrl+D`                                | Dux                                          | Ctrl+AltGr+L                                         | GPUI                    |
| Clipboard, processes, settings, power, lock keys | Dux                                          | Ctrl+AltGr+C / Shift+E / W / Shift+Q / X             | Dux in background       |
| Cheatsheets `Ctrl+G`, keybinds `Mod5+W`          | Dux                                          | Ctrl+AltGr+G / Y                                     | Dux in background       |
| Volume and media keys                            | Dux                                          | Ctrl+AltGr+U/D/M; P/N/Shift+P; I/Shift+I             | Dux in background       |
| Screenshot `Ctrl+Shift+S`                        | Dux toolbar                                  | Ctrl+AltGr+Shift+S                                   | Dux in background       |
| Brightness keys                                  | not bound                                    | not bound                                            | not bound               |
| Screen sharing                                   | wlr portal                                   | GNOME portal (nixpkgs niri module)                   | follows compositor      |
| Bar, notifications, tray                         | Dux                                          | Dux                                                  | GPUI                    |
| Lock, idle, suspend, polkit, wallpaper           | Dux                                          | Dux                                                  | Dux in background       |
| Keyring, autostart, Calendar, Search, Files      | shared modules                               | shared modules                                       | shared modules          |
| Ghostty, Zellij, Zsh, Powerlevel10k              | shared modules                               | same files                                           | same files              |
| Monitors                                         | host.toml                                    | host.toml                                            | follows compositor      |
| Login                                            | DMS greeter, or tuigreet if both compositors | same                                                 | same                    |

## Known differences on niri

- Gaps, dim and shadow styling use the SwayFX theme values; Niri and Dux share
  the same configurable window corner radius.
- The effects profile dims inactive windows to opacity 0.85; performance mode
  leaves them fully opaque.
- Niri has no native window blur setting here. Dux requests its supported
  background effect only in effects mode and checks compositor support.
- Niri keeps its native horizontally scrolling columns. New columns use the
  configured default width, so adjacent columns can peek into view; changing
  focus scrolls the layout without automatically resizing columns.
- On declared keyd keyboards, the physical arrows and navigation block are
  disabled. Caps tap/hold sends Escape/Ctrl; Alt+HJKL emits Alt+arrows, and
  Alt+I/D/O/P/N/M emits Insert/Delete/Home/End/PageDown/PageUp. Niri binds
  do not use those generated keysyms: its shortcuts use only letters and Tab.
  Workspace selection uses the QWERT/ASDFG letter grid rather than the number
  row. Ctrl+Shift+HJKL focuses Niri windows, while Ctrl+AltGr+Shift+HJKL moves
  columns/windows without going through keyd's left-Alt arrow layer.
- Niri's global chords use Ctrl+Alt. Vimium's unmodified navigation keys and
  Neovim's Ctrl+HJKL / Ctrl+W window navigation remain distinct. Dux commands
  use Ctrl+AltGr; their key chords do not overlap Niri's Ctrl+Alt shortcuts.
- Zellij uses keyd-generated Alt+arrows for pane movement and Alt+Shift+V/B
  for tab movement; floating panes use Alt+V.
- `desktop.visualProfile` selects effects on desktop and performance on laptop.
  Both keep the focus ring and shared 16-pixel corner radius; only desktop
  enables selective Niri animations, shadows and Dux effects.
- No `resize` mode, and no per-window idle inhibit for fullscreen windows.
- `Ctrl+Alt+Tab`, letter-grid workspace selection, and AltGr+HJKL movement act
  on Niri's scrollable layout.
- Applications open tiled by default; fullscreen remains a manual shortcut.
- Column width: `my.desktop.niri.columnWidth` (default `0.8`), for example in
  `modules/hosts/<host>/users/<user>.nix`.

## Manual checklist

Run each line in `sway-dux`, then in the other environment.

- [ ] Login: greeter appearance, default session, keyring unlocked.
- [ ] Every hotkey in the matrix, on every keyboard with a keyd remap.
- [ ] `Ctrl`+drag moves a window; `Ctrl`+click in a browser behaves as in Sway.
- [ ] Niri keeps native column widths as focus changes; adjacent columns can
      peek into view without automatic resizing or fullscreen.
- [ ] Desktop effects profile animates selected transitions; laptop performance
      profile keeps the focus ring but disables motion and shadows.
- [ ] Applications start tiled; only `Ctrl+Alt+V` requests fullscreen.
- [ ] Ghostty: font, size, theme, opacity, padding, cursor, no title bar; Zellij tabs.
- [ ] GTK and Qt apps: theme, icons, cursor, font, scale.
- [ ] Wallpaper, gaps, corners, shadows, dim, blur behind Ghostty.
- [ ] Bar, tray, launcher, notifications, volume OSD, power menu.
- [ ] Lock, suspend and resume, polkit prompt.
- [ ] Screenshot, screen sharing in Chromium, clipboard history.
- [ ] Monitor positions, focus at startup, mirror on and off.
- [ ] Bitwarden unlocks, then SOPS secrets and `ssh-add -l` work.
- [ ] XWayland application starts.
- [ ] `systemctl --user --failed` is empty.
