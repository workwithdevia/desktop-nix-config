# ==============================================================================
# Makefile — nix-config
#
# Build and maintenance targets for the hosts declared in `flake.nix`.
# Recipes run INSIDE `nix develop` to use tools installed in the devShell
# (alejandra, shfmt, prettier, statix, deadnix, nvd...).
#
# Quick usage:
#   make help                     -> list all targets
#   make build                    -> build the default host (desktop)
#   make build HOST=laptop   -> build a specific host
#   make build-all                -> build all hosts
#   make diff                     -> compare the build with the active system
#   make specs                    -> list the host's specialisations
#   make persist-audit            -> read-only persistence audit
#   make lab-up / lab-down        -> start or stop the local SecurityAudit lab
#   make format / lint / check
# ==============================================================================

SHELL := $(shell command -v bash)
.DEFAULT_GOAL := help

# ------------------------------------------------------------------------------
# Variables
# ------------------------------------------------------------------------------

# Default host (override with: make build HOST=laptop)
HOST  ?= desktop

# Deployment behavior: ask (default), no (dry-run only), or yes (apply automatically).
APPLY ?= ask

DECLARATION_ROOT := $(abspath ../desktop-nix-host)
FLAKE := $(DECLARATION_ROOT)
LOCAL_FLAKE := path:$(DECLARATION_ROOT)
REMOTE_FLAKE := github:workwithdevia/desktop-nix-host
CORE_OVERRIDE := --override-input desktop-nix-config "path:$(CURDIR)"
export NIX_FLAKE_REF := $(LOCAL_FLAKE)
export NIX_HOSTS_ROOT := $(DECLARATION_ROOT)
export IMPLEMENTATION_ROOT := $(CURDIR)

# make environments HOST=x ENVIRONMENTS="sway-dux niri-dux" DEFAULT_ENVIRONMENT=niri-dux
ENVIRONMENTS ?=
DEFAULT_ENVIRONMENT ?=

# Nix with flakes + nix-command (experimental features)
NIX := nix --extra-experimental-features "nix-command flakes"

# Run a command inside the environment declared in `flake.nix`
DEV := nix develop "$(LOCAL_FLAKE)" $(CORE_OVERRIDE) -c

# Build with `nix build` output (plain logs, without nom's TUI)
BUILD := $(DEV) nix build $(CORE_OVERRIDE) --no-link -L

# Host toplevel path in the flake (`\#` prevents make from treating it as a comment)
TOPLEVEL = $(LOCAL_FLAKE)\#nixosConfigurations.$(HOST).config.system.build.toplevel
REMOTE_TOPLEVEL = $(REMOTE_FLAKE)\#nixosConfigurations.$(HOST).config.system.build.toplevel

# ------------------------------------------------------------------------------
# Help
# ------------------------------------------------------------------------------

help: ## Show this help
	@echo "nix-config — available targets:"
	@echo ""
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'
	@echo ""
	@echo "  HOST variable = $(HOST)  (change with: make build HOST=laptop)"

# ------------------------------------------------------------------------------
# Development environment
# ------------------------------------------------------------------------------

develop: ## Enter the interactive development shell (nix develop)
	$(NIX) develop

shell: develop ## Alias for `develop`

# ------------------------------------------------------------------------------
# Build
# ------------------------------------------------------------------------------

build: ## Build the host (HOST) with nix build (without nom TUI)
	$(BUILD) $(TOPLEVEL)

build-all: ## Build all hosts discovered from the Nix flake inventory
	$(DEV) bash ./scripts/ci/build-affected-hosts.sh --all
hosts: ## List hosts from nixosConfigurations
	$(DEV) bash ./scripts/ci/host-inventory.sh names

host-inventory-update: ## Regenerate docs/generated/host-inventory.md
	$(DEV) bash ./scripts/ci/host-inventory.sh update

host-inventory-check: ## Check generated host inventory for drift
	$(DEV) bash ./scripts/ci/host-inventory.sh check

environments: ## Choose a host's login environments (HOST, ENVIRONMENTS, DEFAULT_ENVIRONMENT)
	@DECLARATION_ROOT="$(DECLARATION_ROOT)" bash ./scripts/set-environments.sh $(HOST) $(foreach e,$(ENVIRONMENTS),--environment $(e)) \
		$(if $(DEFAULT_ENVIRONMENT),--default-environment $(DEFAULT_ENVIRONMENT))

persistence-update: ## Regenerate ../desktop-nix-host persistence snapshots
	$(DEV) env DECLARATION_ROOT="$(DECLARATION_ROOT)" bash ./scripts/update-persisted-paths.sh

build-affected: ## Build hosts affected by the current Git range
	$(DEV) bash ./scripts/ci/build-affected-hosts.sh

# ------------------------------------------------------------------------------
# Deployment
# ------------------------------------------------------------------------------

switch: deploy ## Alias for the validated deployment workflow

deploy-check: ## Evaluate, build and simulate the GitHub host configuration
	$(NIX) flake check "$(REMOTE_FLAKE)" --no-write-lock-file --no-build
	$(NIX) build --no-link -L "$(REMOTE_TOPLEVEL)"
	@system="$$( $(NIX) eval --raw "$(REMOTE_TOPLEVEL).outPath" --no-write-lock-file )"; \
		$(NIX) develop "$(REMOTE_FLAKE)" -c nvd diff /run/current-system "$$system"
	sudo nixos-rebuild dry-activate --flake "$(REMOTE_FLAKE)#$(HOST)"

deploy: deploy-check ## Simulate deployment, then ask before applying it
	@case "$(APPLY)" in \
		yes) sudo nixos-rebuild switch --flake "$(REMOTE_FLAKE)#$(HOST)" ;; \
		no) echo "Dry run completed. The running system was not changed." ;; \
		ask) \
			read -r -p "Apply the validated configuration to $(HOST)? [y/N] " answer || answer=; \
			case "$$answer" in \
				y|Y|yes|YES|Yes) sudo nixos-rebuild switch --flake "$(REMOTE_FLAKE)#$(HOST)" ;; \
				*) echo "Deployment cancelled. The running system was not changed." ;; \
			esac ;; \
		*) echo "Invalid APPLY value: $(APPLY). Use ask, no or yes." >&2; exit 2 ;; \
	esac

# ------------------------------------------------------------------------------
provision-identity: ## Ensure a host has its physical SOPS SSH identity (HOST, SSH_TARGET)
	@test -n "$(SSH_TARGET)" || { echo "Usage: make provision-identity HOST=laptop SSH_TARGET=operator@192.168.40.12" >&2; exit 2; }
	$(NIX) run "$(REMOTE_FLAKE)#create-host-bootstrap" -- "$(HOST)"
	$(NIX) run "$(REMOTE_FLAKE)#deploy-host-bootstrap" -- "$(HOST)" "$(SSH_TARGET)" --existing

# Code quality and validation
# ------------------------------------------------------------------------------

format: ## Format Nix, shell, Markdown, and YAML with nix fmt
	$(NIX) fmt .
	$(NIX) fmt "$(LOCAL_FLAKE)"

fmt: format ## Alias de `format`

quality-fix: ## Apply automatic Nix cleanup and formatting
	$(DEV) deadnix --edit
	$(DEV) statix fix .
	$(DEV) statix fix "$(FLAKE)"
	$(NIX) fmt .
	$(NIX) fmt "$(LOCAL_FLAKE)"

lint: ## Static linting: statix + deadnix
	$(DEV) statix check
	$(DEV) statix check "$(FLAKE)"
	$(DEV) deadnix --fail .
	$(DEV) deadnix --fail "$(FLAKE)"

secrets-audit: ## Scan the working tree for secrets with redacted output
	@$(DEV) gitleaks dir --redact --verbose --no-banner . || { \
		printf '%s\n' 'Secret scan failed. Review the redacted finding above; do not suppress it without verification.' >&2; \
		exit 1; \
	}
	@$(DEV) gitleaks dir --redact --verbose --no-banner "$(FLAKE)" || { \
		printf '%s\n' 'Host declarations secret scan failed. Review the redacted finding above; do not suppress it without verification.' >&2; \
		exit 1; \
	}

check: secrets-audit ## Check the complete flake (evaluation + checks)
	$(NIX) flake check "$(LOCAL_FLAKE)" $(CORE_OVERRIDE) --no-write-lock-file

validate: quality-fix lint check ## Fix, lint, and check the repository

diff: ## Build and read-only comparison with /run/current-system
	@system="$$( $(NIX) eval $(CORE_OVERRIDE) --no-write-lock-file --raw $(TOPLEVEL).outPath )"; \
		$(BUILD) $(TOPLEVEL) && \
		$(DEV) nvd diff /run/current-system "$$system"

specs: ## List the host's specialisations (HOST)
	$(NIX) eval $(CORE_OVERRIDE) --no-write-lock-file --json "$(LOCAL_FLAKE)#nixosConfigurations.$(HOST).config.specialisation" --apply builtins.attrNames

persist-audit: ## Run the read-only persistence audit (needs features.persistAudit)
	@command -v persist-audit >/dev/null || { echo "Enable features.persistAudit in ../desktop-nix-host/hosts/<host>/host.toml and switch to it." >&2; exit 1; }
	@persist-audit

lab-up: ## Start Juice Shop and DVWA on loopback only (SecurityAudit profile)
	@test -f "$(HOME)/.config/containers/systemd/security-audit-lab.network" || { echo "Quadlets are missing: run this target from SecurityAudit"; exit 1; }
	systemctl --user daemon-reload
	systemctl --user start security-audit-juice-shop.service security-audit-dvwa.service

lab-down: ## Stop the local lab containers
	@test -f "$(HOME)/.config/containers/systemd/security-audit-lab.network" || { echo "Quadlets are missing: this target is only available in SecurityAudit"; exit 1; }
	systemctl --user stop security-audit-juice-shop.service security-audit-dvwa.service security-audit-lab-network.service

# ------------------------------------------------------------------------------
# Updates and cleanup
# ------------------------------------------------------------------------------

update: ## Update flake inputs (nix flake update)
	$(NIX) flake update --flake "$(LOCAL_FLAKE)"

clean: ## Remove build symlinks and the local direnv cache
	find . -maxdepth 1 -type l -name 'result*' -delete
	rm -rf .direnv

gc: ## Garbage-collect old user and system Nix generations (requires sudo)
	nix-collect-garbage -d
	sudo nix-collect-garbage -d

rebuild-boot: ## Install the profile for the next boot (requires sudo)
	sudo nixos-rebuild boot --flake "$(REMOTE_FLAKE)#$(HOST)"
