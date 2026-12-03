{workProfile, ...}: let
  packageModules = import ../profiles/work-profile-packages.nix;
in {
  imports =
    if builtins.hasAttr workProfile packageModules
    then [packageModules.${workProfile}]
    else throw "Unknown work profile: ${workProfile}";
}
