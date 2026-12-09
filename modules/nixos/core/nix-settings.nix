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
      dates = "weekly";
      options = "--delete-older-than 1d";
    };
  };

  programs.nix-ld.enable = true;

  # Expose nix-ld libraries to dlopen()-loaded native extensions (e.g. NumPy).
  environment.sessionVariables.LD_LIBRARY_PATH = "/run/current-system/sw/share/nix-ld/lib";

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
