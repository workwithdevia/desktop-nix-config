{
  pkgs,
  inputs,
  ...
}: let
  gpuiShell = import ./package.nix {inherit pkgs inputs;};
in {
  imports = [./theme.nix];

  home.packages = [gpuiShell];

  # GPUi Shell creates its default configuration on first launch.
  systemd.user.services.gpui-shell = {
    Unit = {
      Description = "GPUi Shell desktop surfaces";
      After = ["graphical-session.target"];
      PartOf = ["graphical-session.target"];
    };
    Service = {
      Type = "simple";
      ExecStart = "${gpuiShell}/bin/gpuishell";
      Restart = "on-failure";
      RestartSec = "2s";
    };
    Install.WantedBy = ["graphical-session.target"];
  };
}
