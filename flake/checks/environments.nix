# Environment selection, Sway -> niri shortcut parity and niri config validation.
{
  pkgs,
  lib,
  validate,
  declarations,
  hostMetadata,
  mkHost,
  discover,
}: let
  name = builtins.head (builtins.attrNames hostMetadata);
  raw = builtins.fromTOML (builtins.readFile (declarations + "/hosts/${name}/host.toml"));
  base = removeAttrs raw ["desktop" "environments" "defaultEnvironment"];

  accepts = input: (builtins.tryEval (builtins.deepSeq (validate name input) true)).success;
  require = condition: message: condition || throw "environments: ${message}";

  wronglyAccepted = builtins.attrNames (lib.filterAttrs (_: accepts) {
    "empty list" = base // {environments = [];};
    "not a list" = base // {environments = "sway-dux";};
    "unknown name" = base // {environments = ["sway-foo"];};
    "duplicates" = base // {environments = ["sway-dux" "sway-dux"];};
    "default outside the list" =
      base
      // {
        environments = ["sway-dux"];
        defaultEnvironment = "niri-dux";
      };
    "several without default" = base // {environments = ["sway-dux" "niri-dux"];};
    "mixed shells" =
      base
      // {
        environments = ["sway-dux" "niri-gpui"];
        defaultEnvironment = "sway-dux";
      };
    "both forms" =
      base
      // {
        environments = ["sway-dux"];
        desktop.compositors = ["sway"];
      };
  });

  single = environment: (validate name (base // {environments = [environment];})).desktop;
  several = validate name (base
    // {
      environments = ["sway-dux" "niri-dux"];
      defaultEnvironment = "niri-dux";
    });

  # One evaluated host per environment, without work-profile specialisations.
  homeOf = environment: let
    metadata = validate name (base // {environments = [environment];});
    host = (mkHost name metadata).extendModules {
      modules = [{specialisation = lib.mkForce {};}];
    };
  in
    host.config.home-manager.users.${metadata.primaryUser};

  fileText = home: path: home.xdg.configFile.${path}.text;

  # "bindsym $mod+Shift+h ..." and "Ctrl+Shift+H { ... }" compare as sorted parts.
  normalise = key:
    lib.concatStringsSep "+" (lib.sort builtins.lessThan
      (lib.splitString "+" (lib.toLower (builtins.replaceStrings ["$mod"] ["Ctrl"] key))));
  keysOf = pattern: text:
    map (m: normalise (builtins.head m)) (builtins.filter (m: m != null)
      (map (builtins.match pattern) (lib.splitString "\n" text)));

  # Top-level bindsym lines only: indented ones belong to the resize mode.
  swayKeys = keysOf "bindsym ([^ ]+) .*" (fileText (homeOf "sway-dux") "sway/config.d/keymaps");
  niriHome = homeOf "niri-dux";
  niriKeys = keysOf " *([A-Za-z0-9_+]+) \\{.*" (fileText niriHome "niri/config.kdl");
  missing = lib.subtractLists niriKeys swayKeys;

  validated = lib.mapAttrsToList (environment: _:
    pkgs.writeText "niri-${environment}.kdl" (fileText (homeOf environment) "niri/config.kdl"))
  (lib.filterAttrs (_: e: e.compositor == "niri") discover.environments);
in
  assert require (wronglyAccepted == []) "accepted invalid input: ${lib.concatStringsSep ", " wronglyAccepted}";
  assert require (lib.all (e:
    single e
    == {
      compositors = [discover.environments.${e}.compositor];
      inherit (discover.environments.${e}) shell;
    }) (builtins.attrNames discover.environments)) "wrong desktop selection";
  assert require (several.desktop.compositors == ["niri" "sway"]) "the default must come first";
  assert require (accepts base && (validate name base).environments == ["sway-dux"]) "no declaration must mean sway-dux";
  assert require (swayKeys != [] && missing == []) "Sway shortcuts missing on niri: ${lib.concatStringsSep ", " missing}";
    pkgs.runCommand "environments" {nativeBuildInputs = [pkgs.niri];} ''
      for config in ${lib.concatStringsSep " " validated}; do
        niri validate -c "$config"
      done
      touch "$out"
    ''
