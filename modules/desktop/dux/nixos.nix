{
  pkgs,
  inputs,
  hostMetadata,
  ...
}: let
  bitwardenPlugin = pkgs.callPackage ./bitwarden-dankbar {
    bitwardenSrc = inputs.bitwarden-dankbar;
  };
in {
  imports = [
    ../common/ssh-agent.nix
    inputs.dux-shell.nixosModules.dank-material-shell
  ];

  # The Bitwarden plugin creates this socket when the vault is unlocked.
  my.desktop.sshAgentSocket = "qs-bitwarden-cli/ssh-agent.sock";

  my.persistence = let
    state = [
      ".config/dms"
      ".local/state/dms"
      ".config/Bitwarden CLI"
      ".local/state/qs-bitwarden-cli"
    ];
  in {
    directories = state ++ [".cache/dms" ".local/share/qs-bitwarden-cli"];
    requiredMounts = state;
  };

  programs.gpu-screen-recorder.enable = true;

  # DDC/CI brightness of external monitors. Raw I2C access, so only the
  # primary user gets it, not the greeter.
  hardware.i2c.enable = true;
  users.users.${hostMetadata.primaryUser}.extraGroups = ["i2c"];

  # This is the upstream GitHub module option namespace. There is deliberately
  # no programs.dux-shell or pkgs.dux-shell reference in this configuration.
  programs.dank-material-shell = {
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
          hash = "sha256-6S78NAbcrHifUe+UMtHS9+dyR/eE/SCs0R6H0oeaERo=";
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
        src = bitwardenPlugin;
      };
    };
  };

  environment.systemPackages = with pkgs; [
    bitwarden-cli
    jq
    wl-clipboard
    libsecret
    glib
    libargon2
    nodejs
  ];
}
