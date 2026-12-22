{workProfile, ...}: let
  packageModules = import ../roles/common/work-profile-packages.nix;
in {
  imports =
    if builtins.hasAttr workProfile packageModules
    then [packageModules.${workProfile}]
    else throw "Unknown work profile: ${workProfile}";
}
