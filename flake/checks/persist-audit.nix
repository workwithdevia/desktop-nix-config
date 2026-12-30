# persistAudit must add its command only when the host opts in.
{
  pkgs,
  lib,
  hostMetadata,
  mkHost,
}: let
  name = builtins.head (builtins.attrNames hostMetadata);
  meta = hostMetadata.${name};

  installed = enabled:
    builtins.elem "persist-audit" (map lib.getName
      (mkHost name (meta // {features = meta.features // {persistAudit = enabled;};}))
      .config.environment.systemPackages);
in
  assert installed true || throw "persistAudit enabled but persist-audit is not installed";
  assert !(installed false) || throw "persist-audit is installed while persistAudit is disabled";
    pkgs.runCommand "persist-audit-feature" {} ''
      touch "$out"
    ''
