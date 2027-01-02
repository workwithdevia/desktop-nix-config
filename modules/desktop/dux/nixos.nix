{
  pkgs,
  inputs,
  lib,
  hostMetadata,
  ...
}: let
  enabledPlugins = lib.unique (
    lib.concatMap
    (name: hostMetadata.userSettings.${name}.desktop.dux.plugins)
    hostMetadata.users
  );
  hasPlugin = name: builtins.elem name enabledPlugins;
  bitwardenPlugin = pkgs.callPackage ./bitwarden-dankbar {
    bitwardenSrc = inputs.bitwarden-dankbar;
  };
in {
  imports = [
    ../common/ssh-agent.nix
    inputs.dux-shell.nixosModules.dank-material-shell
  ];

  # The Bitwarden plugin creates this socket when the vault is unlocked.
  my.desktop.sshAgentSocket = lib.mkIf (hasPlugin "bitwarden") "qs-bitwarden-cli/ssh-agent.sock";

  my.persistence = let
    state = [".config/dms" ".local/state/dms"];
    bitwardenRequiredState = [
      ".config/Bitwarden CLI"
      ".local/state/qs-bitwarden-cli"
    ];
  in {
    directories =
      state
      ++ [".cache/dms"]
      ++ lib.optionals (hasPlugin "bitwarden") (
        bitwardenRequiredState ++ [".local/share/qs-bitwarden-cli"]
      );
    requiredMounts = state ++ lib.optionals (hasPlugin "bitwarden") bitwardenRequiredState;
  };

  programs.gpu-screen-recorder.enable = hasPlugin "screenCaptureToolbar";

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

    plugins =
      lib.optionalAttrs (hasPlugin "dockerManager") {
        DockerManager = {
          enable = true;
          src = pkgs.fetchFromGitHub {
            owner = "LuckShiba";
            repo = "DmsDockerManager";
            rev = "v1.4.0";
            hash = "sha256-6S78NAbcrHifUe+UMtHS9+dyR/eE/SCs0R6H0oeaERo=";
          };
        };
      }
      // lib.optionalAttrs (hasPlugin "screenCaptureToolbar") {
        screenCaptureToolbar = {
          enable = true;
          src = pkgs.fetchFromGitHub {
            owner = "JDKamalakar";
            repo = "DMS-ScreenCapture_Toolbar";
            rev = "v3.0.2";
            hash = "sha256-+NvazS3OOJTmW3WPiOe9KpjkbJIzn5KkuhISAb/1sto=";
          };
        };
      }
      // lib.optionalAttrs (hasPlugin "bitwarden") {
        bitwardenDankbar = {
          enable = true;
          src = bitwardenPlugin;
        };
      };
  };

  environment.systemPackages = with pkgs;
    [
      jq
      wl-clipboard
      glib
    ]
    ++ lib.optionals (hasPlugin "bitwarden") [
      bitwarden-cli
      libsecret
      libargon2
      nodejs
    ];
}
