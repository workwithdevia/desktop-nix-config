# Desktop environments

An environment is a compositor plus a shell. `sway-dux` is the reference.

```toml
# hosts/<host>/host.toml, above the first table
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

| Area                                             | sway-dux                                     | niri-dux                                         | gpui (both compositors) |
| ------------------------------------------------ | -------------------------------------------- | ------------------------------------------------ | ----------------------- |
| Modifiers, XKB, numlock, touchpad                | reference                                    | same; `mod-key "Ctrl"`                           | follows compositor      |
| Focus, move, close, fullscreen                   | containers                                   | columns and windows                              | follows compositor      |
| Workspaces 1-10                                  | numbered                                     | named if pinned to a monitor, else dynamic index | follows compositor      |
| `Ctrl+Tab`, move without following               | yes                                          | yes                                              | follows compositor      |
| `Ctrl+R`                                         | resize mode, h/j/k/l                         | cycles widths; `Mod5+F` maximises                | follows compositor      |
| `Mod5+B`, `Mod5+S`                               | split layout                                 | tabbed column, consume or expel                  | follows compositor      |
| `Ctrl+Shift+F`                                   | float 400x225 at 1500,800                    | same, by script                                  | follows compositor      |
| `Ctrl+Mod5+R`                                    | reload                                       | reload (niri also live-reloads)                  | follows compositor      |
| Mirror `Ctrl+M`, `Ctrl+E`                        | wl-present                                   | wl-mirror                                        | follows compositor      |
| Launcher `Ctrl+D`                                | Dux                                          | Dux                                              | GPUI                    |
| Clipboard, processes, settings, power, lock keys | Dux                                          | Dux                                              | **missing**             |
| Cheatsheets `Ctrl+G`, keybinds `Mod5+W`          | Dux                                          | Dux                                              | **missing**             |
| Volume and media keys                            | Dux                                          | Dux                                              | **missing**             |
| Screenshot `Ctrl+Shift+S`                        | Dux toolbar                                  | Dux toolbar                                      | **missing**             |
| Brightness keys                                  | not bound                                    | not bound                                        | not bound               |
| Screen sharing                                   | wlr portal                                   | GNOME portal (nixpkgs niri module)               | follows compositor      |
| Bar, notifications, tray                         | Dux                                          | Dux                                              | GPUI                    |
| Lock, idle, suspend, polkit, wallpaper           | Dux                                          | Dux                                              | Dux in background       |
| Keyring, autostart, Calendar, Search, Files      | shared modules                               | shared modules                                   | shared modules          |
| Ghostty, Zellij, Zsh, Powerlevel10k              | shared modules                               | same files                                       | same files              |
| Monitors                                         | host.toml                                    | host.toml                                        | follows compositor      |
| Login                                            | DMS greeter, or tuigreet if both compositors | same                                             | same                    |

## Known differences on niri

- Gaps, radius, dim, shadow and blur passes are read from the SwayFX theme file.
- Dimming uses opacity 0.85, so it shows the background instead of darkening.
- Blur radius has no exact equivalent; niri's default offset and xray are used.
- No `smart_gaps`: a single window sits at the left, at the column width.
- No `resize` mode, and no per-window idle inhibit for fullscreen windows.
- `Ctrl+Tab`, directions and moves act on niri's scrollable layout.
- Column width: `my.desktop.niri.columnWidth` (default `0.8`), for example in
  `hosts/<host>/users/<user>.nix`.

## Manual checklist

Run each line in `sway-dux`, then in the other environment.

- [ ] Login: greeter appearance, default session, keyring unlocked.
- [ ] Every hotkey in the matrix, on every keyboard with a keyd remap.
- [ ] `Ctrl`+drag moves a window; `Ctrl`+click in a browser behaves as in Sway.
- [ ] One window is 80% wide; with two, the other peeks in the remaining width.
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
