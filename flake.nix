{
  description = "nix-config with explicit NixOS/Home Manager module layers";

  inputs = {
    # ==========================================================
    # NIXPKGS
    # ==========================================================

    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    nix-ld = {
      url = "github:Mic92/nix-ld";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # ==========================================================
    # HOME MANAGER
    # ==========================================================

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # ==========================================================
    # NUR
    # ==========================================================

    nur.url = "github:nix-community/NUR";

    # ==========================================================
    # WINAPPS
    # ==========================================================

    winapps = {
      url = "github:winapps-org/winapps";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # ==========================================================
    # SECRETS
    # ==========================================================

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # ==========================================================
    # ZSH TOOLS
    # ==========================================================

    ohmyzsh = {
      url = "github:ohmyzsh/ohmyzsh";
      flake = false;
    };

    zsh-autosuggestions = {
      url = "github:zsh-users/zsh-autosuggestions";
      flake = false;
    };

    zsh-syntax-highlighting = {
      url = "github:zsh-users/zsh-syntax-highlighting";
      flake = false;
    };

    powerlevel10k = {
      url = "github:romkatv/powerlevel10k";
      flake = false;
    };

    zsh-history-substring-search = {
      url = "github:zsh-users/zsh-history-substring-search";
      flake = false;
    };

    zsh-select = {
      url = "github:z-shell/zsh-select";
      flake = false;
    };

    zsh-autoswitch-conda = {
      url = "github:rappdw/zsh-autoswitch-conda";
      flake = false;
    };

    zsh-system-clipboard = {
      url = "github:kutsan/zsh-system-clipboard";
      flake = false;
    };

    impermanence.url = "github:nix-community/impermanence";

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";

    bitwarden-dankbar = {
      url = "git+https://github.com/coldi1337/dms-bitwarden-cli?ref=refs/tags/dms/1.12.0-dms.2&rev=299161aa02dd6dad7f8061be41224fc4bc2c21b2";
      flake = false;
    };
  };

  outputs = inputs:
    import ./flake/outputs.nix inputs;
}
