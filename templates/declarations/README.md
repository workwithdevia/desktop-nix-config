# Declarations repository

1. Run `nix flake init -t github:workwithdevia/desktop-nix-config#declarations`.
2. Copy `hosts/`, `users/` and `.sops.yaml` here. Do not re-encrypt anything.
3. `git add` the files, then run `nix flake check`.

Create hosts with `nix run .#new-host -- --help`.
