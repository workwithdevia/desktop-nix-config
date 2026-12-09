{
  config,
  pkgs,
  ...
}: let
  # Gentle Shell was installed through Pi's Path B (inside existing Pi).
  # Reuse the existing per-user Pi package; do not install another npm copy.
  gentlePackage = "${config.home.homeDirectory}/.pi/agent/npm/node_modules/gentle-pi";
  gentleLauncher = "${gentlePackage}/bin/gentle-shell.mjs";

  # Pi's current Nix wrapper uses Node 24. nodejs_24 satisfies gentle-pi's
  # declared Node engine and remains pinned by this repository's flake.lock.
  node = pkgs.nodejs_24;

  gentleShell = pkgs.writeShellApplication {
    name = "gentle-shell";
    runtimeInputs = [node];
    text = ''
      launcher="${gentleLauncher}"
      if [[ ! -r "$launcher" ]]; then
        echo "gentle-shell: launcher not found: $launcher" >&2
        echo "Install gentle-pi inside Pi (Path B), then run home-manager switch." >&2
        exit 127
      fi

      # Path B uses the existing Pi home, credentials, models and extensions.
      # Avoid adding --link twice when the caller supplied it explicitly.
      if [[ "''${1-}" == "--link" ]]; then
        exec "${node}/bin/node" "$launcher" "$@"
      else
        exec "${node}/bin/node" "$launcher" --link "$@"
      fi
    '';
  };
in {
  home.packages = [gentleShell];
}
