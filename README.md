# ❄️ nix-config — NixOS + Home Manager

> Reproducible, secure, declarative configuration for NixOS workstations.

> Need to provide project context to an agent? Use [PROJECT_CONTEXT.md](./PROJECT_CONTEXT.md), written to be passed as a prompt. Suggested future work is tracked in [ROADMAP.md](./ROADMAP.md); roadmap items are proposals, not implementation authorization.

## 🖥️ Hosts

The host inventory is generated from
`~/desktop-nix-host/hosts/<host>/host.toml`: [host inventory](docs/generated/host-inventory.md).
The declarations repository is the host flake root and imports this
implementation through its pinned `desktop-nix-config` input.

| Host      | Type                    | NixOS profile                     | Home Manager profile             | `specialArgs`      |
| --------- | ----------------------- | --------------------------------- | -------------------------------- | ------------------ |
| `desktop` | Desktop (multi-monitor) | `roles/desktop` + `desktop.nixos` | `roles/desktop` + `desktop.home` | `role = "desktop"` |
| `laptop`  | Laptop                  | `roles/laptop` + `desktop.nixos`  | `roles/laptop` + `desktop.home`  | `role = "laptop"`  |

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
├── AGENTS.md                           # Repository instructions for agents (Pi)
├── Makefile                            # Build and deployment targets via nix develop
├── .gitlab-ci.yml                      # CI/CD pipeline (nix fmt, statix, flake check, build)
├── .editorconfig                       # Consistent code style
├── .envrc                              # direnv (automatic devShell)
├── .sops.yaml                          # sops-nix configuration (AGE keys)
├── .gitignore
├── commitlint.config.js                # commitlint rules
├── prek.toml                           # prek (git hooks) configuration
├── modules/
│   ├── hosts/                          # Host-specific Nix implementation
│   │   ├── desktop/                    #   Hardware and exceptional host-user modules
│   │   └── laptop/
│   ├── users/                          # User-specific Home Manager implementation
│   ├── roles/                          # Form factor: common, desktop, laptop
│   ├── desktop/                        # Desktop components and compositions
│   │   ├── compositions/               #   sway-dux, niri-dux
│   │   └── sway/ niri/ dux/ common/    #   Independent components
│   ├── features/                       # Auto-discovered optional features
│   ├── nixos/                          # NixOS modules (system-level)
│   │   ├── default.nix
│   │   ├── core/                       #   Locale, user, audio, Nix settings, security, Wi-Fi,
│   │   │   ├── default.nix
│   │   │   ├── locale.nix
│   │   │   ├── audio.nix               #     PipeWire + WirePlumber
│   │   │   ├── nix-settings.nix
│   │   │   ├── persistence.nix         #     Home tmpfs and persistent paths
│   │   │   ├── security-cis.nix        #     Hardening CIS Benchmark (5 flags)
│   │   │   ├── security.nix
│   │   │   ├── user.nix
│   │   │   └── wifi.nix
│   │   ├── secrets/                    #   sops-nix (AGE encryption)
│   │   ├── services/                   #   gitlab-runner
│   │   └── virtualisation/             #   Podman (Common)
│   └── home/                           # Home Manager modules (user-level)
│       ├── default.nix
│       ├── work-profile.nix            #   Select packages from workProfile
│       ├── brave.nix (inactive) / chromium.nix / firefox.nix (inactive)
│       ├── fzf.nix / git.nix / session.nix
│       ├── vscode.nix / zed.nix (inactive)
│       ├── winapps/                    #   Inactive
│       ├── packages/                   #   Common baseline and per-mode packages
│       │   ├── default.nix
│       │   ├── fonts.nix
│       │   ├── apps/                   #     Media, office, torrent (Common)
│       │   ├── cli/                    #     core, network
│       │   ├── dev/                    #     apps, compilers, containers, lsp (Development)
│       │   ├── design/                 #     Draw.io, FreeCAD/BIM, and graphics (Design)
│       │   ├── security-audit/         #     Auditing, local analysis, and practice lab
│       │   │   └── lab/                #       Isolated Quadlets: Juice Shop and DVWA
│       ├── services/                   #   megacmd-sync
│       ├── zsh/                        #   Shell + p10k + plugins
│       ├── ghostty/                    #   Terminal emulator
│       ├── zellij/                     #   Terminal multiplexer
│       ├── nvim/                       #   Neovim (lazy.nvim)
│       └── ...
├── scripts/
│   ├── install.sh                      # Install from ISO (disko + nixos-install)
│   ├── validate-commit-msg             # Commit-message validation
│   └── ci/                             # CI scripts (check-branch, check-commits)
```

Host, user and public identity declarations live in the separate
`~/desktop-nix-host` repository. Run host evaluations from that repository;
its `lib.mkOutputs` call composes the declarations with this implementation.
Host-only declaration changes do not alter this repository's flake lock.
Host-specific Disko layouts live under `hosts/<host>/disko/` there. Hardware
configuration, shared and exceptional NixOS/Home Manager modules, scripts and
`.sops.yaml` remain here.

## 🏗️ Architecture

### Hosts and users

Declarations are data and can live in their own repository: see
[declarations and implementation](docs/architecture/hosts-and-users.md).

See [hosts and users](docs/architecture/hosts-and-users.md). Docker, libvirt, Android and Waydroid are opt-in host features.

### Roles and desktop compositions

`flake/hosts.nix` combines each host's roles with the compositor list and shell declared in `[desktop]` in `host.toml`, then adds users and host features. Sway, Niri, Dux and GPUi Shell are independent components; a host may select either compositor or both. See [desktop composition](docs/architecture/desktop-composition.md).

`desktop.visualProfile` declares either `effects` or `performance`. The desktop enables Niri animations and shadows plus Dux effects; the laptop disables those effects. Dux theme and light mode are declared per user, while SOPS identity mode and optional Dux plugins are declared per host-user in `[userSettings.<user>]`. Niri shares the configured 16-pixel corner radius and keeps its native scrolling columns and configured default column width; its Dux composition provides shell shortcuts through DMS IPC.

WinApps and its launcher are installed as NixOS packages only on `desktop`, by the `winapps` feature; the laptop does not receive them. The Home Manager module in `modules/home/winapps/` is not part of the active imports.

Calendar, Search, and Files use the NixOS modules provided by nixpkgs in `modules/desktop/dux/`; their services and desktop integration remain at the system layer. Calendar preferences are declared per user in Home Manager. Packages specific to Development, Design, and SecurityAudit are added only in their specialisations.

The Brave, Firefox and Zed modules are retained as inactive code. Sway and Niri are independently selectable from `host.toml`; no compositor is activated implicitly by adding applications or work-profile packages.

Work profiles are selected per host through `profiles.build` and `profiles.default`. Desktop builds Development as its base plus Design and SecurityAudit specialisations; laptop builds only its SecurityAudit base, with no extra work-mode specialisations. Common configuration is shared, while each selected mode adds only its own packages. SecurityAudit includes AFL++ for local fuzzing and static analysis of Kubernetes manifests (kube-linter and kube-score). Use these tools only on your own code and environments or on explicitly authorised targets. No phishing, wireless-cracking, active-exploitation, remote-scanning, or C2 tools were added. Design includes Draw.io for process-flow and P&ID diagrams. FreeCAD provides BIM/Arch tools for conceptual spatial layouts; it is not a substitute for process-engineering software. Older generations may appear alongside the current generation until explicitly garbage-collected.

### Local practice lab (SecurityAudit)

SecurityAudit installs Quadlets for OWASP Juice Shop and DVWA on a Podman network with `Internal=true`, no container egress route, no host volumes, and no privileged mode. Ports are published only on loopback: Juice Shop at `127.0.0.1:3000` and DVWA at `127.0.0.1:8081`. Podman pulls the images before starting the containers; nothing starts automatically.

```sh
make lab-up    # start only the two local lab services
make lab-down  # stop them
```

The `latest` tags are mutable; choose and pin image digests before using the lab regularly. No remote compute or credential-recovery workflow is configured. The `enableC2Frameworks` option exists only in SecurityAudit, defaults to false, and currently gates an empty package list; no C2 framework is included.

SecurityAudit provides `gpu-remote`, a read-only provider selector for Runpod and Salad, plus a local-only Hashcat benchmark. Runpod supports account, limits, GPU catalog/pricing, and data-center reads; Salad supports an organization's GPU class and published-price catalog. Every provider request is a fixed HTTPS `GET`; the client cannot create, start, stop, or delete resources and has no SSH or remote workload support. Both SOPS integrations are enabled only on `desktop`, where `runpod-api-key` and `salad-api-key` are present in the encrypted host secrets. Each secret is declared with mode `0400` only in SecurityAudit. Use only `account:read` and `catalog:read` scopes for Runpod. The documented API hosts are production endpoints without a documented sandbox; queries read real provider account/catalog data but do not create resources or incur GPU compute charges. Tests use mocked responses. See [the GPU provider client safety notes](./modules/home/packages/security-audit/gpu-remote/README.md).

### Runpod, Salad, and local lab scope

`gpu-remote` is limited to provider catalog reads and a local Hashcat benchmark; it does not run remote cracking. The local Juice Shop and DVWA lab uses an internal network bound to `127.0.0.1`; `make lab-up` and `make lab-down` are available for manual operation. `enableC2Frameworks` remains disabled with an empty package list.

The systemd-boot generation limit is 10; this limits visible boot entries but does not garbage-collect generations or enable automatic GC.

The `role-boundaries` check in `flake/checks/` evaluates the Common and per-mode package modules, excludes helper packages generated by Home Manager by default, and verifies that the role package sets are disjoint. It also confirms that local-analysis tools, the opt-in Runpod SOPS secret, and lab Quadlets are exclusive to SecurityAudit, while preserving assertions for specialisations, labels, Home Manager activation, WinApps, and `podman-compose`.

### Host metadata

Each `../desktop-nix-host/hosts/<host>/host.toml` is validated by
`flake/meta-schema.nix`; missing, unknown or mistyped fields stop evaluation.
`flake/hosts.nix` also passes it to NixOS and Home Manager as `hostMetadata`.

| Host metadata           | Effect                                                                                 |
| ----------------------- | -------------------------------------------------------------------------------------- |
| `roles`                 | Imports each `modules/roles/<role>/`                                                   |
| `[desktop]`             | Selects `compositors = ["sway"]`, `["niri"]` or both, plus `shell = "dux"` or `"gpui"` |
| `features.<name>`       | Turns on `modules/features/<name>/`                                                    |
| `displays` / `keyboard` | Translated into the configuration of the selected compositor (and console and XKB)     |
| `homeTmpfsSize`         | Sets the size of the `/home` tmpfs                                                     |

From `~/desktop-nix-host`, preview a host with
`nix run .#new-host -- <name> --role <role> --compositor sway --shell gpui --user <user> --host-age-recipient "$HOST_AGE_RECIPIENT" --implementation-root ../desktop-nix-config`;
repeat `--compositor` to enable both. Add `--apply` to write the declaration
and implementation.
Set `HOST_AGE_RECIPIENT` to the output of
`ssh-to-age -i /path/to/ssh_host_ed25519_key.pub` first.
Stage newly created files in both repositories before Nix evaluates them;
staging does not create a commit.

### Security (Security First)

The CIS Benchmark hardening options are enabled by default on both hosts:

| Option                              | desktop | laptop              |
| ----------------------------------- | ------- | ------------------- |
| `my.security.enableAppArmor`        | ✅      | ✅                  |
| `my.security.enableKernelHardening` | ✅      | ✅                  |
| `my.security.enableFirewallStrict`  | ✅      | ✅                  |
| `my.security.enableAuditd`          | ✅      | ❌ (battery saving) |
| `my.security.enableFail2ban`        | ✅      | ✅                  |

`my.security.enableOpenSSH` is also typed in the project namespace; it controls SSH and is not one of the five CIS flags.

Secrets are managed with **sops-nix** (AGE encryption). Plaintext credentials must never be committed.

Home Manager uses each user's physical SSH key at `~/.ssh/sops_ed25519` for SOPS on both hosts: `workwithdevia` on the desktop and `operator` on the laptop. Normal Home Manager SOPS operations do not require Bitwarden. Each `system-secrets.yaml` is encrypted for both that host's `hostAgeRecipient` and the administration Bitwarden identity, allowing an administrator with the Bitwarden socket to recover installation data such as the account password and nested user-key envelope. The corresponding physical SOPS key is stored in that host's system secrets as an AGE envelope encrypted for administration recovery. A user's physical identity decrypts only that host's Home Manager `secrets.yaml`. The public administration descriptor in `../desktop-nix-host/identities/administration/` is separate and is never installed as a user's SOPS identity.

```sh
cd ~/desktop-nix-host
nix run .#create-host-bootstrap -- desktop
nix run .#deploy-host-bootstrap -- desktop workwithdevia@DESKTOP_IP --existing
nix run .#create-host-bootstrap -- laptop
nix run .#deploy-host-bootstrap -- laptop operator@LAPTOP_IP --existing
```

Run `nix flake check` and host evaluations from `~/desktop-nix-host`. The
implementation repository's Makefile targets use that checkout and override
its implementation input with the local implementation worktree for validation.

Run recovery and provisioning helpers on an administration machine with Bitwarden unlocked. The one-time bootstrap remains encrypted in `/dev/shm` on that machine. The helper removes it after provisioning an existing host, or after transferring it to a LiveUSB for a new installation. Both physical identities are persisted through the declared `.ssh` Impermanence directory. The Bitwarden Dux plugin and SSH-agent socket are a separate optional desktop capability; they do not change the SOPS identity provider.

For a Bitwarden-backed Home Manager identity on an administration host, initialize the user identity manually while the key is loaded:

```sh
mkdir -p "$HOME/.config/sops/age"
age-plugin-sshagent keygen -k "desktop git" -o "$HOME/.config/sops/age/sshagent-desktop-git.txt"
SOPS_AGE_KEY_FILE="$HOME/.config/sops/age/sshagent-desktop-git.txt" sops <command>
```

Add the printed public AGE recipient to SOPS recipient configuration and re-encrypt only the intended files manually. The Bitwarden Dux plugin, its Home Manager settings and bar widget are available only when the host-user declaration selects the plugin and grants agent access. NixOS boot-time decryption remains host-key based and does not depend on the user agent. Do not store private keys in the repository. Anyone with access to the SSH agent, including through agent forwarding, can derive the corresponding AGE identity.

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
bash <(curl -sSL https://gitlab.com/NAMESPACE-group/desktop/nix-config/-/raw/main/scripts/install.sh)
```

It can also be run from the host declarations checkout with
`nix run .#install -- --host desktop --declarations-dir .`. The installer
should only be run from the NixOS ISO.

3. Enter the host name (`desktop` or `laptop`).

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
# From desktop-nix-config:
nix fmt
nix fmt -- --check
statix check

# From ~/desktop-nix-host:
nix flake check
```

`nix fmt` is the unified entry point: it runs Alejandra, shfmt, and Prettier
over the selected checkout. Run it once in each repository; encrypted SOPS
files are excluded.

### Build per host

```bash
cd ~/desktop-nix-host
nix build .#nixosConfigurations.desktop.config.system.build.toplevel --no-link
nix build .#nixosConfigurations.laptop.config.system.build.toplevel --no-link
```

### Deployment

```bash
# Fetch host declarations from GitHub and switch
sudo nixos-rebuild switch --flake github:workwithdevia/desktop-nix-host#desktop

# Update dependencies
cd ~/desktop-nix-host
nix flake update
```

The host flake fetches declarations from GitHub; its `flake.lock` pins the
implementation revision. Update that lock when intentionally adopting a newer
implementation. Local `make build` targets remain for validation against the
working trees; `make deploy` and `make rebuild-boot` use the GitHub host flake.
The host flake and declaration changes must be pushed to GitHub before these
remote commands can use them; local uncommitted changes are not fetched.

If a switch fails after building, do not assume the previous system is still
active or retry blindly. Check `/run/current-system`, inspect `systemctl
--failed`, and review the specific failed unit before deciding what to do next.
Some transient rebuild units may no longer be available after the command exits.

### Makefile (build and maintenance)

The `Makefile` groups common commands using the devShell tools:

```bash
make help              # List all targets
make build             # Build desktop
make build HOST=laptop
make build-all         # Build all hosts
make diff              # Build and read-only comparison with the active system
make specs             # List desktop specialisations
make specs HOST=laptop
make persist-audit     # Read-only audit of non-persisted paths
make lab-up            # Start Juice Shop and DVWA on loopback (SecurityAudit)
make lab-down          # Stop the local lab
make format            # Same as nix fmt
make deploy            # Validate and switch from the GitHub host flake
make deploy HOST=laptop
make switch            # Validate and switch from the GitHub host flake
make clean             # Remove result/result-* and the local .direnv cache
make gc                # Garbage-collect old generations (requires sudo)
make rebuild-boot      # Install the configuration for the next boot (sudo)
make format / lint / check / validate
make develop           # Enter nix develop
```

The audit inspects the home tmpfs and several common root paths. Uncovered files in the home may be lost on reboot; root paths are reported only as not managed by impermanence, since the current root filesystem is ext4. It is the opt-in [`persistAudit`](modules/features/persistAudit/README.md) feature; set `settings.persistAudit.scanPaths` in `host.toml` to choose the system directories.

## 📋 Main stack

| Category                  | Technology                                                    |
| ------------------------- | ------------------------------------------------------------- |
| **OS**                    | NixOS (26.11)                                                 |
| **Configuration manager** | Home Manager                                                  |
| **Compositor**            | Niri (Wayland) + Dux Shell                                    |
| **Shell**                 | Zsh + Powerlevel10k + plugins                                 |
| **Terminal**              | Ghostty + Zellij                                              |
| **Editor**                | Neovim (lazy.nvim) + VS Code                                  |
| **Browser**               | Chromium                                                      |
| **Virtualisation**        | Podman (libvirt, Waydroid, Android, and Docker not activated) |
| **Secrets**               | sops-nix (AGE encryption)                                     |
| **Backups**               | MEGAcmd ↔ MEGA (local offline sync)                           |
| **CI/CD**                 | GitLab CI + GitLab Runner                                     |
| **Hardening**             | AppArmor, auditd, fail2ban, kernel lockdown, firewall         |

## References

- [NixOS Manual](https://nixos.org/manual/nixos/stable/)
- [Home Manager Manual](https://nix-community.github.io/home-manager/)
- [sops-nix](https://github.com/Mic92/sops-nix)
- [disko](https://github.com/nix-community/disko)
- [CIS Benchmark](https://www.cisecurity.org/benchmark/distribution_independent_linux)
