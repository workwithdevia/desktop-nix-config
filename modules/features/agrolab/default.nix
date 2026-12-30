{lib}: {
  description = "AgroLab working directories owned by the primary user.";
  options = {
    root = lib.mkOption {
      type = lib.types.strMatching "/.+";
      default = "/agrolab";
    };
    directories = lib.mkOption {
      type = lib.types.listOf lib.types.nonEmptyStr;
      default = ["workspaces" "cache" "tmp" "datasets" "experiments" "assets"];
    };
  };
  check = settings: _: let
    safe = path:
      builtins.match "[A-Za-z0-9._/-]+" path
      != null
      && !(builtins.elem ".." (lib.splitString "/" path));
  in
    lib.optional (!(safe settings.root))
    "settings.agrolab.root must not contain spaces or '..'"
    ++ lib.optional (!(lib.all (d: safe d && !(lib.hasPrefix "/" d)) settings.directories))
    "settings.agrolab.directories must be relative paths without spaces or '..'";
  nixos = [./nixos.nix];
}
