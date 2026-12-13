{pkgs, ...}: {
  nix = {
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      auto-optimise-store = false;
    };

    gc = {
      automatic = true;
      dates = "daily";
      options = "--delete-older-than 2d";
    };

    optimise = {
      automatic = true;
      dates = "daily";
      persistent = true;
    };
  };

  programs.nix-ld.enable = true;

  systemd.services.nix-gc.postStart = ''
    echo "Actualizando entradas del bootloader..."

    /run/current-system/bin/switch-to-configuration boot
  '';

  programs.nix-ld.libraries = with pkgs; [
    portaudio
  ];

  nixpkgs = {
    config = {
      permittedInsecurePackages = [
        "electron-39.8.10"
      ];
      allowUnfree = true;
    };
  };
}
