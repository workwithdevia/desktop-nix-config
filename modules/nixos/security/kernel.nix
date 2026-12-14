{
  config,
  lib,
  ...
}: let
  cfg = config.my.security;
in {
  options.my.security = {
    enableAppArmor = lib.mkEnableOption "AppArmor LSM";
    enableAuditd = lib.mkEnableOption "auditd logging";
    enableKernelHardening = lib.mkEnableOption "kernel hardening params";
  };

  config = {
    security.apparmor.enable = cfg.enableAppArmor;
    security.auditd.enable = cfg.enableAuditd;
    boot.kernelParams = lib.mkIf cfg.enableKernelHardening [
      "mitigations=auto"
      "slab_nomerge"
      "page_poison=1"
      "init_on_alloc=1"
      "init_on_free=1"
      "random.trust_cpu=off"
    ];
  };
}
