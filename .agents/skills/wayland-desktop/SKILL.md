---
name: wayland-desktop
description: Use when troubleshooting or configuring SwayFX, Wayland, DankMaterialShell (DMS), terminals, input, display managers, graphics, or desktop services.
---

# Wayland desktop workflow

- Inspect the active compositor/session, running processes, user systemd units, environment, and actual config ownership before changing anything.
- This environment has used SwayFX and DankMaterialShell (DMS), but confirm active packages, unit names, and versions; do not assume upstream defaults match the user's modules.
- Distinguish compositor effects (blur, shadows, opacity, borders) from terminal rendering and application transparency. Do not try to solve one layer by editing another.
- For GPU issues, inspect `glxinfo -B`, `eglinfo` when available, `lspci`, Mesa driver, and Wayland session. An integrated GPU can still provide hardware acceleration.
- For systemd user services, inspect `systemctl --user status/show` and journal logs. Do not restart or stop services without authorization.
- Prefer declarative NixOS/Home Manager changes. Do not manually edit live config files managed by Home Manager.
- Keep resource use modest; avoid adding multiple desktop daemons or heavyweight dependencies for cosmetic changes.
