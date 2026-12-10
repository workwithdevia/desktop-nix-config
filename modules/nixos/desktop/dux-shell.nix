{
  pkgs,
  inputs,
  ...
}: let
  bitwardenPlugin = pkgs.callPackage ../../../pkgs/bitwarden-dankbar {
    bitwardenSrc = inputs.bitwarden-dankbar;
  };
in {
  programs.dux-shell = {
    enable = true;

    systemd = {
      enable = true;
      restartIfChanged = true;
    };

    plugins = {
      DockerManager = {
        enable = true;

        src = pkgs.fetchFromGitHub {
          owner = "LuckShiba";
          repo = "DmsDockerManager";
          rev = "v1.4.0";
          hash = "sha256-VoJCaygWnKpv0s0pqTOmzZnPM922qPDMHk4EPcgVnaU=";
        };
      };

      screenCaptureToolbar = {
        enable = true;

        src = pkgs.fetchFromGitHub {
          owner = "JDKamalakar";
          repo = "DMS-ScreenCapture_Toolbar";
          rev = "v3.0.2";
          hash = "sha256-+NvazS3OOJTmW3WPiOe9KpjkbJIzn5KkuhISAb/1sto=";
        };
      };

      bitwardenDankbar = {
        enable = true;
        # Includes the upstream QML plugin and all three Nix-built Rust helpers.
        src = bitwardenPlugin;
      };
    };
  };

  # Runtime dependencies used by Bitwarden Dankbar. Rust and Cargo are build
  # inputs of pkgs/bitwarden-dankbar and are not installed into the workstation.
  environment.systemPackages = with pkgs; [
    bitwarden-cli
    jq
    wl-clipboard
    libsecret # secret-tool / Secret Service client
    glib # gdbus
    libargon2 # argon2 helper used by quick unlock
    nodejs # unlock prompt helper in this plugin generation
  ];
}
