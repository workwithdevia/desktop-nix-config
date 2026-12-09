{
  config,
  pkgs,
  ...
}: let
  version = "0.1.35";
  engram = pkgs.callPackage ./engram-package.nix {};

  appPayload = pkgs.stdenvNoCC.mkDerivation {
    pname = "gentle-shell-gpui-payload";
    inherit version;

    src = pkgs.fetchurl {
      url = "https://github.com/Gentleman-Programming/gentle-shell-gpui/releases/download/v${version}/gentle-shell-gpui-${version}-linux-x86_64.tar.gz";
      hash = "sha256-Pvlm0dMpFV1CGmrj1R5kNL/lHToCaw3b5KMb2SG2jfc=";
    };

    nativeBuildInputs = [pkgs.gnutar];
    dontUnpack = true;

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/libexec/gentle-shell-gpui"
      tar -xzf "$src" --strip-components=1 -C "$out/libexec/gentle-shell-gpui"
      test -x "$out/libexec/gentle-shell-gpui/gentle-shell-gpui" \
        || { echo "Upstream archive layout changed; expected gentle-shell-gpui at archive root." >&2; exit 1; }
      runHook postInstall
    '';

    meta = {
      description = "Official Gentle Shell native desktop application payload";
      homepage = "https://github.com/Gentleman-Programming/gentle-shell-gpui";
      platforms = ["x86_64-linux"];
    };
  };

  # GPUI must use an isolated Gentle Shell home. The user's ordinary
  # `gentle-shell` command remains untouched and may continue to target Pi.
  # Reuse the gentle-pi package already installed in ~/.pi/agent and the same
  # Node 24 runtime supplied by the Home Manager Pi wrapper.
  gpuiGentleShellLauncher = pkgs.writeShellApplication {
    name = "gentle-shell-gpui-agent";
    runtimeInputs = [pkgs.nodejs_24];
    text = ''
      launcher="${config.home.homeDirectory}/.pi/agent/npm/node_modules/gentle-pi/bin/gentle-shell.mjs"
      if [[ ! -r "$launcher" ]]; then
        echo "gentle-shell-gpui: installed gentle-pi launcher not found: $launcher" >&2
        exit 127
      fi
      exec node "$launcher" "$@"
    '';
  };

  fhsRuntime = pkgs.buildFHSEnv {
    name = "gentle-shell-gpui";

    targetPkgs = pkgs:
      with pkgs; [
        # GTK and WebKitGTK 4.1 required by the upstream Linux application.
        gtk3
        webkitgtk_4_1
        glib
        glib-networking
        gdk-pixbuf
        pango
        cairo
        fontconfig
        freetype
        libxkbcommon

        # Vulkan / Mesa and common Wayland + X11 client libraries.
        vulkan-loader
        mesa
        libdrm
        libgbm
        libsoup_3
        wayland
        libX11
        libxcb
        libxcursor
        libxrandr
        libxi
        libxrender
        libxfixes
        libxext
        libxcomposite
        libxdamage
        libxinerama

        # Audio and media support.
        alsa-lib
        libpulseaudio
        portaudio
        gst_all_1.gstreamer
        gst_all_1.gst-plugins-base
        gst_all_1.gst-plugins-good

        # Desktop integration and common runtime dependencies.
        dbus
        openssl
        zstd
        shared-mime-info
        gsettings-desktop-schemas
        adwaita-icon-theme
        git
      ];

    profile = ''
      export GENTLE_SHELL_BIN="${gpuiGentleShellLauncher}/bin/gentle-shell-gpui-agent"
      export GENTLE_SHELL_ARGS="--link"
      export ENGRAM_BIN="${engram}/bin/engram"
      export ENGRAM_DATA_DIR="${config.home.homeDirectory}/.engram"
      export GENTLE_AI_HOME="${config.home.homeDirectory}/.gentle-ai"
      export GENTLE_AI_ENGRAM_BIN="${engram}/bin/engram"
      export GENTLE_AI_NO_SELF_UPDATE=1
      export PATH="${config.home.profileDirectory}/bin:${pkgs.nodejs_24}/bin:$PATH"
      # The FHS runtime supplies conventional library paths. Keep the host's
      # broad nix-ld LD_LIBRARY_PATH out of this application environment.
      export LD_LIBRARY_PATH="/run/opengl-driver/lib:/run/opengl-driver-32/lib:/usr/lib:/usr/lib32"
      unset NIX_LD NIX_LD_LIBRARY_PATH
    '';

    runScript = "${appPayload}/libexec/gentle-shell-gpui/gentle-shell-gpui";

    meta = {
      description = "Gentle Shell native desktop workspace for AI coding agents";
      homepage = "https://github.com/Gentleman-Programming/gentle-shell-gpui";
      platforms = ["x86_64-linux"];
      mainProgram = "gentle-shell-gpui";
    };
  };
in {
  home.packages = [fhsRuntime];

  xdg.desktopEntries.gentle-shell-gpui = {
    name = "Gentle Shell";
    genericName = "AI coding workspace";
    comment = "Native desktop workspace for Gentle Shell agents";
    exec = "${fhsRuntime}/bin/gentle-shell-gpui";
    icon = "applications-development";
    terminal = false;
    categories = ["Development" "IDE"];
    startupNotify = true;
  };
}
