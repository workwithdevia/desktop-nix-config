{
  lib,
  hostMetadata,
  ...
}:
lib.mkIf hostMetadata.features.auditd {
  my.security.enableAuditd = true;
}
