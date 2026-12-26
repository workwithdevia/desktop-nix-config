{
  config,
  lib,
  pkgs,
  hostMetadata ? {},
  ...
}: let
  cfg = config.my.agent.piSandbox;
  sandboxPath = lib.makeBinPath [
    pkgs.coreutils
    pkgs.findutils
    pkgs.git
    pkgs.gnugrep
    pkgs.gawk
    pkgs.nodejs
  ];
  piSandbox = pkgs.writeShellApplication {
    name = "pi-sandbox";
    runtimeInputs = [pkgs.bubblewrap pkgs.coreutils pkgs.findutils];
    text = ''
      set -euo pipefail

      die() { echo "pi-sandbox: $*" >&2; exit 2; }
      workdir="$(realpath -- "$PWD")"
      real_home="$(realpath -- "$HOME")"
      [[ -d "$workdir" ]] || die "the working directory does not exist"
      [[ "$workdir" != "$real_home" ]] || die "do not run pi-sandbox from HOME; use the project directory"
      case "$workdir" in
        "$real_home"/.ssh|"$real_home"/.ssh/*|\
        "$real_home"/.gnupg|"$real_home"/.gnupg/*|\
        "$real_home"/.config/sops|"$real_home"/.config/sops/*|\
        "$real_home"/.config/age|"$real_home"/.config/age/*|\
        "$real_home"/.local/share/keyrings|"$real_home"/.local/share/keyrings/*)
          die "sensitive path rejected: $workdir" ;;
      esac

      pi_command="$(command -v pi || true)"
      [[ -n "$pi_command" ]] || die "pi not found in PATH"
      pi_bin="$(readlink -f -- "$pi_command")"
      [[ "$pi_bin" == /nix/store/* ]] || die "pi does not resolve to an executable in /nix/store"

      config_dir="''${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}"
      seed="$(mktemp -d "''${TMPDIR:-/tmp}/pi-sandbox-seed.XXXXXX")"
      trap 'rm -rf -- "$seed"' EXIT

      # Copy only non-credential configuration. Do not copy auth.json,
      # models.json, mcp.json, .env files, keys or user profiles.
      for item in keybindings.json extensions skills themes agents prompts; do
        if [[ -e "$config_dir/$item" ]]; then
          cp -a -- "$config_dir/$item" "$seed/"
        fi
      done
      # Start from empty Pi settings: custom models, MCP and auth configuration
      # remain outside the sandbox. Provider keys must be exported explicitly.
      printf '{}\n' > "$seed/settings.json"
      find "$seed" -type f \\
        \( -name 'auth.json' -o -name 'models.json' -o -name 'mcp.json' \\
        -o -name '.env' -o -name '*.pem' -o -name '*.key' -o -name '*.age' \\
        -o -name 'credentials*' \) -delete
      chmod -R a-w "$seed"

      uid="$(id -u)"
      gid="$(id -g)"
      safe_path="${sandboxPath}:$(dirname -- "$pi_bin")"
      term="''${TERM:-xterm-256color}"
      lang="''${LANG:-C.UTF-8}"
      args=(
        --die-with-parent
        --unshare-user --uid 0 --gid 0
        --unshare-pid --unshare-ipc --unshare-uts
        --ro-bind /nix/store /nix/store
        --proc /proc
        --dev /dev
        --tmpfs /tmp
        --tmpfs /home
        --dir /home/sandbox
        --dir /home/sandbox/.pi
        --tmpfs /root
        --dir /workspace
        --bind "$workdir" /workspace
        --dir /seed
        --ro-bind "$seed" /seed/pi-agent
        --ro-bind-try /etc/resolv.conf /etc/resolv.conf
        --ro-bind-try /etc/ssl /etc/ssl
        --ro-bind-try /etc/passwd /etc/passwd
        --ro-bind-try /etc/group /etc/group
        --ro-bind-try /etc/hosts /etc/hosts
        --ro-bind-try /etc/nsswitch.conf /etc/nsswitch.conf
        --ro-bind-try /etc/localtime /etc/localtime
        --chdir /workspace
        --setenv HOME /home/sandbox
        --setenv USER sandbox
        --setenv LOGNAME sandbox
        --setenv PATH "$safe_path"
        --setenv TERM "$term"
        --setenv LANG "$lang"
        --setenv PI_CODING_AGENT_DIR /tmp/pi-agent
      )

      # These variables are only passed if the operator exported them
      # explicitly. The full host environment is never inherited.
      for name in OPENAI_API_KEY OPENROUTER_API_KEY ANTHROPIC_API_KEY \\
        GEMINI_API_KEY GOOGLE_API_KEY DEEPSEEK_API_KEY GROQ_API_KEY \\
        LITELLM_MASTER_KEY; do
        if [[ -n "''${!name:-}" ]]; then
          args+=(--setenv "$name" "''${!name}")
        fi
      done

      exec bwrap "''${args[@]}" -- ${pkgs.bash}/bin/bash -euc '
        mkdir -p "$PI_CODING_AGENT_DIR"
        cp -a /seed/pi-agent/. "$PI_CODING_AGENT_DIR/" 2>/dev/null || true
        exec "$@"
      ' pi-sandbox "$pi_bin" "$@"
    '';
  };
in {
  options.my.agent.piSandbox.enable = lib.mkEnableOption "isolated Bubblewrap execution for Pi";

  config = {
    my.agent.piSandbox.enable = lib.mkDefault (hostMetadata.features.piSandbox or false);
    home.packages = lib.mkIf cfg.enable [piSandbox];
  };
}
