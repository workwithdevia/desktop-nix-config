{
  pkgs,
  inputs,
}: let
  system = pkgs.stdenv.hostPlatform.system;

  # The upstream Nix flake is pinned for source only. Build the patched source
  # directly with this host's nixpkgs and the non-deprecated Crane API.
  swayEnabledSource =
    pkgs.runCommand "gpui-shell-with-sway-backend" {
      nativeBuildInputs = [pkgs.python3 pkgs.coreutils];
    } ''
          mkdir -p "$out"
          cp -a "${inputs.gpui-shell.outPath}/crates" "$out/crates"
          cp -a "${inputs.gpui-shell.outPath}/Cargo.toml" "$out/Cargo.toml"
          chmod -R u+w "$out"
          install -D -m 0644 "${./sway.rs}" "$out/crates/services/src/compositor/sway.rs"

          python3 - "$out" <<'PY'
      from pathlib import Path
      import sys

      root = Path(sys.argv[1])
      nl = chr(10)

      def replace_once(relative, old, new):
          path = root / relative
          content = path.read_text()
          count = content.count(old)
          if count != 1:
              raise SystemExit(f"Expected one GPUI Sway insertion point in {relative}; found {count}")
          path.write_text(content.replace(old, new, 1))

      module = "crates/services/src/compositor/mod.rs"
      replace_once(module, "pub mod niri;" + nl, "pub mod niri;" + nl + "pub mod sway;" + nl)
      replace_once(
          module,
          "No supported compositor detected (Hyprland, Niri or Mango)",
          "No supported compositor detected (Hyprland, Niri, Mango or Sway)",
      )
      replace_once(
          module,
          "            CompositorBackend::Mango => (mango::fetch_full_state()?, None)," + nl,
          "            CompositorBackend::Mango => (mango::fetch_full_state()?, None)," + nl
          + "            CompositorBackend::Sway => (sway::fetch_full_state()?, None)," + nl,
      )
      replace_once(
          module,
          "            CompositorBackend::Mango => mango::start_listener(data.clone(), token.clone())," + nl,
          "            CompositorBackend::Mango => mango::start_listener(data.clone(), token.clone())," + nl
          + "            CompositorBackend::Sway => sway::start_listener(data.clone(), token.clone())," + nl,
      )
      replace_once(
          module,
          "            CompositorBackend::Mango => mango::fetch_full_state()?," + nl,
          "            CompositorBackend::Mango => mango::fetch_full_state()?," + nl
          + "            CompositorBackend::Sway => sway::fetch_full_state()?," + nl,
      )
      replace_once(
          module,
          "        CompositorBackend::Mango => mango::execute_command(command)," + nl,
          "        CompositorBackend::Mango => mango::execute_command(command)," + nl
          + "        CompositorBackend::Sway => sway::execute_command(command)," + nl,
      )
      replace_once(
          module,
          "    } else if mango::is_available() {" + nl
          + "        Some(CompositorBackend::Mango)" + nl
          + "    } else {" + nl,
          "    } else if mango::is_available() {" + nl
          + "        Some(CompositorBackend::Mango)" + nl
          + "    } else if sway::is_available() {" + nl
          + "        Some(CompositorBackend::Sway)" + nl
          + "    } else {" + nl,
      )

      types = "crates/services/src/compositor/types.rs"
      replace_once(
          types,
          "    Niri," + nl + "    Mango," + nl,
          "    Niri," + nl + "    Mango," + nl + "    Sway," + nl,
      )
      replace_once(
          types,
          "            CompositorBackend::Mango => \"Mango\"," + nl,
          "            CompositorBackend::Mango => \"Mango\"," + nl
          + "            CompositorBackend::Sway => \"Sway\"," + nl,
      )
      PY
    '';

  rustBin = inputs.rust-overlay.lib.mkRustBin {} pkgs;
  rustToolchain = rustBin.fromRustupToolchainFile "${inputs.gpui-shell.outPath}/rust-toolchain.toml";
  version = (builtins.fromTOML (builtins.readFile "${inputs.gpui-shell.outPath}/crates/app/Cargo.toml")).package.version;
in
  pkgs.callPackage ./build.nix {
    crane = inputs.crane.mkLib pkgs;
    src = swayEnabledSource;
    cargoLock = "${inputs.gpui-shell.outPath}/Cargo.lock";
    inherit rustToolchain version;
    matugen = inputs.matugen.packages.${system}.default;
  }
