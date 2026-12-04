# ❄️ nix-config — NixOS + Home Manager

> Reproducible, secure, declarative configuration for NixOS workstations.

> Need to provide project context to an agent? Use [PROJECT_CONTEXT.md](./PROJECT_CONTEXT.md), written to be passed as a prompt. Suggested future work is tracked in [ROADMAP.md](./ROADMAP.md); roadmap items are proposals, not implementation authorization.

## 🖥️ Hosts

| Host          | Type                    | NixOS profile                                   | Home Manager profile           | `specialArgs`      |
| ------------- | ----------------------- | ----------------------------------------------- | ------------------------------ | ------------------ |
| `pc-wwd`      | Desktop (multi-monitor) | `common-nixos` + `work-modes` + `desktop-nixos` | `common-home` + `desktop-home` | `isLaptop = false` |
| `pc-portatil` | Laptop                  | `common-nixos` + `work-modes` + `laptop-nixos`  | `common-home` + `laptop-home`  | `isLaptop = true`  |

## 📁 Structure

```
nix-config/
├── flake.nix                           # Entry point: inputs and outputs
├── flake/
│   ├── outputs.nix                     # Flake output composition
│   ├── hosts.nix                       # Host metadata and mkHost factory
│   ├── checks.nix                      # Builds and work-mode boundary assertions
│   ├── formatter.nix                   # Unified Nix, shell, Markdown, and YAML formatter
│   ├── devshell.nix                    # Development environment and tools
│   └── packages.nix                    # Custom flake packages (including install)
├── PROJECT_CONTEXT.md                  # Reusable project context for agents
├── ROADMAP.md                          # Proposed future work; not an implementation plan
├── CLINE.md                            # Concise repository instructions for agents
├── Makefile                            # Build and deployment targets via nix develop
├── .clinerules                         # Expertise rules (Nix and Linux administration)
├── .gitlab-ci.yml                      # CI/CD pipeline (nix fmt, statix, flake check, build)
├── .editorconfig                       # Consistent code style
├── .envrc                              # direnv (automatic devShell)
├── .sops.yaml                          # sops-nix configuration (AGE keys)
├── .gitignore
├── commitlint.config.js                # commitlint rules
├── prek.toml                           # prek (git hooks) configuration
├── hosts/                              # Machine-specific configurations
│   ├── pc-wwd/
│   │   ├── configuration.nix           #   Imports: common-nixos + work-modes + desktop-nixos
│   │   ├── home.nix                    #   Imports: common-home + desktop-home
│   │   ├── disk.nix                    #   Disk partitioning (disko)
│   │   ├── hardware-configuration.nix  #   Generated automatically; do not edit manually
│   │   └── secrets.yaml                #   Encrypted with sops-nix
│   └── pc-portatil/
│       ├── configuration.nix           #   Imports: common-nixos + work-modes + laptop-nixos
│       ├── home.nix                    #   Imports: common-home + laptop-home
│       ├── disk.nix
│       ├── hardware-configuration.nix
│       └── secrets.yaml                #   Encrypted with sops-nix
├── modules/
│   ├── profiles/                       # Profiles reusable across host types
│   │   ├── common-nixos.nix            #   NixOS base (core, desktop, podman, secrets, hardening)
│   │   ├── common-home.nix             #   Home Manager base (shell, editors, browsers)
│   │   ├── desktop-nixos.nix           #   Desktop NixOS extras (GitLab Runner)
│   │   ├── desktop-home.nix            #   Desktop Home Manager extras (rclone, multi-monitor)
│   │   ├── laptop-nixos.nix            #   Laptop NixOS extras (Wi-Fi, TLP, Bluetooth)
│   │   ├── laptop-home.nix             #   Laptop Home Manager extras (eDP-1 display)
│   │   ├── work-modes.nix              #   Development base + specialisations
│   │   └── work-profile-packages.nix   #   Single profile-to-package-module map
│   ├── nixos/                          # NixOS modules (system-level)
│   │   ├── default.nix
│   │   ├── core/                       #   Locale, user, audio, Nix settings, security, Wi-Fi, LUKS/TPM
│   │   │   ├── default.nix
│   │   │   ├── locale.nix
│   │   │   ├── audio.nix               #     PipeWire + WirePlumber
│   │   │   ├── luks-tpm.nix            #     LUKS + TPM2 auto-unlock (laptops)
│   │   │   ├── nix-settings.nix
│   │   │   ├── persistence.nix         #     Home tmpfs and persistent paths
│   │   │   ├── security-cis.nix        #     Hardening CIS Benchmark (5 flags)
│   │   │   ├── security.nix
│   │   │   ├── user.nix
│   │   │   └── wifi.nix
│   │   ├── desktop/                    #   Desktop integrations
│   │   │   ├── default.nix
│   │   │   ├── dux-calendar.nix        #     Calendar + graphical-session service
│   │   │   ├── dux-files.nix           #     Dux Files + DBus integration
│   │   │   ├── dux-search.nix          #     Dux Search + user service
│   │   │   ├── gnome-keyring.nix
│   │   │   ├── niri/                   #   Inactive (not imported)
│   │   │   └── sway/
│   │   ├── secrets/                    #   sops-nix (AGE encryption)
│   │   ├── services/                   #   gitlab-runner
│   │   └── virtualisation/             #   Podman active; other runtimes reserved/inactive
│   │       ├── android.nix             #   Inactive
│   │       ├── docker.nix              #   Inactive
│   │       ├── libvirt.nix             #   Inactive
│   │       ├── podman.nix              #   Active in Common
│   │       └── waydroid/               #   Inactive
│   └── home/                           # Home Manager modules (user-level)
│       ├── default.nix
│       ├── work-profile.nix            #   Select packages from workProfile
│       ├── brave.nix (inactive) / chromium.nix / firefox.nix (inactive)
│       ├── dcal.nix                    #   Per-user Dux Calendar preferences
│       ├── fzf.nix / git.nix / session.nix
│       ├── vscode.nix / zed.nix (inactive)
│       ├── desktop/                    #   Sway + Dux Shell (WinApps module inactive; niri inactive)
│       │   ├── default.nix
│       │   ├── dux-shell/
│       │   ├── niri/                   #   Inactive (not imported)
│       │   ├── sway/
│       │   └── winapps/
│       ├── packages/                   #   Common baseline and per-mode packages
│       │   ├── default.nix
│       │   ├── fonts.nix
│       │   ├── apps/                   #     Media, office, torrent (Common)
│       │   ├── cli/                    #     core, network
│       │   ├── dev/                    #     apps, compilers, containers, lsp (Development)
│       │   ├── design/                 #     Draw.io, FreeCAD/BIM, and graphics (Design)
│       │   ├── security-audit/         #     Auditing, local analysis, and practice lab
│       │   │   └── lab/                #       Isolated Quadlets: Juice Shop and DVWA
│       │   └── wayland/                #     utils
│       ├── services/                   #   rclone-google-drive
│       ├── zsh/                        #   Shell + p10k + plugins
│       ├── wezterm/                    #   Terminal emulator
│       ├── zellij/                     #   Terminal multiplexer
│       ├── nvim/                       #   Neovim (lazy.nvim)
│       └── ...
├── scripts/
│   ├── install.sh                      # Install from ISO (disko + nixos-install)
│   ├── persist-audit.sh                # Read-only persistence audit
│   ├── validate-commit-msg             # Commit-message validation
│   └── ci/                             # CI scripts (check-branch, check-commits)
```

## 🏗️ Architecture

### Profiles (DRY)

Shared host configuration lives in `modules/profiles/`. Each NixOS configuration combines hardware, the common base, the work profile, and host-specific settings. Home Manager combines shared user configuration with host-specific settings.

```nix
# hosts/pc-wwd/configuration.nix — desktop with extended virtualisation
imports = [
  ./hardware-configuration.nix
  ../../modules/profiles/common-nixos.nix
  ../../modules/profiles/work-modes.nix
  ../../modules/profiles/desktop-nixos.nix
];

# hosts/pc-wwd/home.nix — desktop Home Manager
imports = [
  ../../modules/profiles/common-home.nix
  ../../modules/profiles/desktop-home.nix
];
```

```nix
# hosts/pc-portatil/configuration.nix — laptop with Wi-Fi, TLP, and Bluetooth
imports = [
  ./hardware-configuration.nix
  ../../modules/profiles/common-nixos.nix
  ../../modules/profiles/work-modes.nix
  ../../modules/profiles/laptop-nixos.nix
];

# hosts/pc-portatil/home.nix — laptop Home Manager
imports = [
  ../../modules/profiles/common-home.nix
  ../../modules/profiles/laptop-home.nix
];
```

WinApps and its launcher are installed as NixOS packages only on `pc-wwd`, from `modules/profiles/desktop-nixos.nix`; the laptop does not receive them. The Home Manager module in `modules/home/desktop/winapps/` is not part of the active imports.

Calendar, Search, and Files use the NixOS modules provided by nixpkgs in `modules/nixos/desktop/`; their services and desktop integration remain at the system layer. Calendar preferences are declared per user in Home Manager. Packages specific to Development, Design, and SecurityAudit are added only in their specialisations.

The Brave, Firefox, Zed, Docker, Android, libvirt, Waydroid, and Niri modules are retained as inactive code and are not imported by the current profiles. They are not activated implicitly when applications or specialisations are added; activating any of them must be a separate decision for a host or mode.

The three boot modes are Development (the base and default), Design, and SecurityAudit; no separate Common entry is generated. All three share the base configuration and packages, while each mode selects only its own packages. SecurityAudit includes AFL++ for local fuzzing and static analysis of Kubernetes manifests (kube-linter and kube-score). Use these tools only on your own code and environments or on explicitly authorised targets. No phishing, wireless-cracking, active-exploitation, remote-scanning, or C2 tools were added. Design includes Draw.io for process-flow and P&ID diagrams. FreeCAD provides BIM/Arch tools for conceptual spatial layouts; it is not a substitute for process-engineering software. Older generations may remain in the boot menu until explicitly garbage-collected.

### Local practice lab (SecurityAudit)

SecurityAudit installs Quadlets for OWASP Juice Shop and DVWA on a Podman network with `Internal=true`, no container egress route, no host volumes, and no privileged mode. Ports are published only on loopback: Juice Shop at `127.0.0.1:3000` and DVWA at `127.0.0.1:8081`. Podman pulls the images before starting the containers; nothing starts automatically.

```sh
make lab-up    # start only the two local lab services
make lab-down  # stop them
```

The `latest` tags are mutable; choose and pin image digests before using the lab regularly. No remote compute or credential-recovery workflow is configured. The `enableC2Frameworks` option exists only in SecurityAudit, defaults to false, and currently gates an empty package list; no C2 framework is included.

SecurityAudit provides `gpu-remote`, a read-only provider selector for Runpod and Salad, plus a local-only Hashcat benchmark. Runpod supports account, limits, GPU catalog/pricing, and data-center reads; Salad supports an organization's GPU class and published-price catalog. Every provider request is a fixed HTTPS `GET`; the client cannot create, start, stop, or delete resources and has no SSH or remote workload support. Both SOPS integrations are enabled only on `pc-wwd`, where `runpod-api-key` and `salad-api-key` are present in the encrypted host secrets. Each secret is declared with mode `0400` only in SecurityAudit. Use only `account:read` and `catalog:read` scopes for Runpod. The documented API hosts are production endpoints without a documented sandbox; queries read real provider account/catalog data but do not create resources or incur GPU compute charges. Tests use mocked responses. See [the GPU provider client safety notes](./modules/home/packages/security-audit/gpu-remote/README.md).

### Runpod, Salad, and local lab scope

`gpu-remote` is limited to provider catalog reads and a local Hashcat benchmark; it does not run remote cracking. The local Juice Shop and DVWA lab uses an internal network bound to `127.0.0.1`; `make lab-up` and `make lab-down` are available for manual operation. `enableC2Frameworks` remains disabled with an empty package list.

The systemd-boot generation limit is 10; this limits visible boot entries but does not garbage-collect generations or enable automatic GC.

The `role-boundaries` check in `flake/checks.nix` evaluates the Common and per-mode package modules, excludes helper packages generated by Home Manager by default, and verifies that the role package sets are disjoint. It also confirms that local-analysis tools, the opt-in Runpod SOPS secret, and lab Quadlets are exclusive to SecurityAudit, while preserving assertions for specialisations, labels, Home Manager activation, WinApps, and `podman-compose`.

### Dynamic flags (`specialArgs`)

Each host receives build-time flags that modules use to conditionally enable or disable services:

```nix
# flake/hosts.nix
pc-wwd = {
  role = "desktop";
  homeTmpfsSize = "8G";
  displays.commands = [ "output HDMI-A-2 ..." "output DP-2 ..." ];
};

pc-portatil = {
  role = "laptop";
  homeTmpfsSize = "4G";
  displays.commands = [ "output eDP-1 ..." ];
};
```

`mkHost` derives `isLaptop` from `role` and retains `inputs`, `username`, `system`, `hostname`, and `isLaptop` in `specialArgs` for compatibility. It also passes `hostMetadata` to NixOS and Home Manager. The `/home` tmpfs size and Sway displays are generated from this metadata.

| Host metadata       | Effect                                                                                                                    |
| ------------------- | ------------------------------------------------------------------------------------------------------------------------- |
| `role = "laptop"`   | Derives `isLaptop = true`; enables TLP, Bluetooth, and `boot.initrd.systemd`; TPM2 requires manual post-install enrolment |
| `role = "desktop"`  | Derives `isLaptop = false`; enables auditd and the `lockdown=confidentiality` kernel parameter                            |
| `homeTmpfsSize`     | Sets the size of the `/home` tmpfs                                                                                        |
| `displays.commands` | Generates `~/.config/sway/config.d/host-displays`                                                                         |

### Security (Security First)

The CIS Benchmark hardening options are enabled by default on both hosts:

| Option                              | pc-wwd | pc-portatil         |
| ----------------------------------- | ------ | ------------------- |
| `my.security.enableAppArmor`        | ✅     | ✅                  |
| `my.security.enableKernelHardening` | ✅     | ✅                  |
| `my.security.enableFirewallStrict`  | ✅     | ✅                  |
| `my.security.enableAuditd`          | ✅     | ❌ (battery saving) |
| `my.security.enableFail2ban`        | ✅     | ✅                  |

`my.security.enableOpenSSH` is also typed in the project namespace; it controls SSH and is not one of the five CIS flags.

Secrets are managed with **sops-nix** (AGE encryption). Plaintext credentials must never be committed.

Home Manager provides `age-plugin-sshagent` for SOPS workflows using an Ed25519 key loaded in the Bitwarden SSH agent. Initialize its user identity manually while the key is loaded:

```sh
mkdir -p "$HOME/.config/sops/age"
age-plugin-sshagent keygen -k "wwd git" -o "$HOME/.config/sops/age/sshagent-wwd-git.txt"
SOPS_AGE_KEY_FILE="$HOME/.config/sops/age/sshagent-wwd-git.txt" sops <command>
```

Add the printed public AGE recipient to SOPS recipient configuration and re-encrypt only the intended files manually. The plugin is available to Home Manager's SOPS environment and user commands; NixOS boot-time decryption remains host-key based and does not depend on the user agent. Do not store private keys in the repository. Anyone with access to the SSH agent, including through agent forwarding, can derive the corresponding AGE identity.

### CI/CD

The GitLab CI pipeline runs automatically for each push and merge request:

```yaml
stages: [format-lint, check, build]
# alejandra --check  →  statix check  →  flake check  →  build both hosts
```

## 🚀 Installation

1. Boot from the NixOS ISO.
2. Run the installation script from the ISO:

```bash
bash <(curl -sSL https://gitlab.com/workwithdevia-group/desktop/nix-config/-/raw/main/scripts/install.sh)
```

It can also be run from a checkout with `nix run .#install -- --host pc-wwd`. The installer should only be run from the NixOS ISO.

3. Enter the host name (`pc-wwd` or `pc-portatil`).

The script:

- Clones the repository.
- Partitions the disk with **disko**.
- Installs NixOS with `nixos-install --flake`.

## 🛠️ Development

### Requirements

- [Nix](https://nixos.org) with flakes enabled.
- [direnv](https://direnv.net/) + [nix-direnv](https://github.com/nix-community/nix-direnv) (recommended).

### Development environment

```bash
cd nix-config   # direnv activates the devShell automatically
# or manually:
nix develop
```

| Tool                         | Usage                                                |
| ---------------------------- | ---------------------------------------------------- |
| `alejandra`                  | Nix formatter                                        |
| `shfmt`                      | Shell script formatter                               |
| `prettier`                   | Markdown and YAML formatter (excluding sops secrets) |
| `deadnix`                    | Find dead code in `.nix` files                       |
| `statix`                     | Nix linter                                           |
| `shellcheck`                 | Static analysis for shell scripts                    |
| `jq`                         | Read JSON data in audit utilities                    |
| `nil` / `nixd`               | Editor language servers                              |
| `nom` (`nix-output-monitor`) | Readable build logs                                  |
| `nvd`                        | Compare package generations                          |
| `make` (`gnumake`)           | Build and deployment targets via `Makefile`          |
| `nixos-rebuild`              | `nixos-rebuild switch --flake`                       |
| `colmena`                    | Multi-host remote deployment (future)                |

### Local validation (pre-commit)

```bash
nix fmt
nix fmt -- --check
statix check
nix flake check
```

`nix fmt` is the unified entry point: it runs Alejandra, shfmt, and Prettier, excluding `hosts/*/secrets.yaml`.

### Build per host

```bash
nix build .#nixosConfigurations.pc-wwd.config.system.build.toplevel --no-link
nix build .#nixosConfigurations.pc-portatil.config.system.build.toplevel --no-link
```

### Deployment

```bash
# Build and switch locally
sudo nixos-rebuild switch --flake .#pc-wwd

# Update dependencies
nix flake update
```

If a switch fails after building, do not assume the previous system is still
active or retry blindly. Check `/run/current-system`, inspect `systemctl
--failed`, and review the specific failed unit before deciding what to do next.
Some transient rebuild units may no longer be available after the command exits.

### Makefile (build and maintenance)

The `Makefile` groups common commands using the devShell tools:

```bash
make help              # List all targets
make build             # Build pc-wwd
make build HOST=pc-portatil
make build-all         # Build all hosts
make diff              # Build and read-only comparison with the active system
make specs             # List pc-wwd specialisations
make specs HOST=pc-portatil
make persist-audit     # Read-only audit of non-persisted paths
make lab-up            # Start Juice Shop and DVWA on loopback (SecurityAudit)
make lab-down          # Stop the local lab
make format            # Same as nix fmt
make deploy            # Build and nixos-rebuild switch for pc-wwd
make deploy HOST=pc-portatil
make switch            # Run nixos-rebuild switch only (sudo)
make clean             # Remove result/result-* and the local .direnv cache
make gc                # Garbage-collect old generations (requires sudo)
make rebuild-boot      # Install the configuration for the next boot (sudo)
make format / lint / check / validate
make develop           # Enter nix develop
```

The audit inspects the home tmpfs and several common root paths. Uncovered files in the home may be lost on reboot; root paths are reported only as not managed by impermanence, since the current root filesystem is ext4. Additional root paths can be specified in `scripts/persist-audit.sh`.

## 📋 Main stack

| Category                  | Technology                                                    |
| ------------------------- | ------------------------------------------------------------- |
| **OS**                    | NixOS (unstable)                                              |
| **Configuration manager** | Home Manager                                                  |
| **Compositor**            | Sway (Wayland) + Dux Shell (+ Niri, inactive)                 |
| **Shell**                 | Zsh + Powerlevel10k + plugins                                 |
| **Terminal**              | WezTerm + Zellij                                              |
| **Editor**                | Neovim (lazy.nvim) + VS Code                                  |
| **Browser**               | Chromium                                                      |
| **Virtualisation**        | Podman (libvirt, Waydroid, Android, and Docker not activated) |
| **Secrets**               | sops-nix (AGE encryption)                                     |
| **Backups**               | rclone → Google Drive                                         |
| **CI/CD**                 | GitLab CI + GitLab Runner                                     |
| **Hardening**             | AppArmor, auditd, fail2ban, kernel lockdown, firewall         |

## References

- [NixOS Manual](https://nixos.org/manual/nixos/stable/)
- [Home Manager Manual](https://nix-community.github.io/home-manager/)
- [sops-nix](https://github.com/Mic92/sops-nix)
- [disko](https://github.com/nix-community/disko)
- [CIS Benchmark](https://www.cisecurity.org/benchmark/distribution_independent_linux)
