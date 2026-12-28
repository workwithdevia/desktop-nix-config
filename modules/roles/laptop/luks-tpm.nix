# Profile: luks-tpm — Disk encryption with TPM2 auto-unlock (laptops)
# Imported by the laptop role only.
_: {
  /*
    boot.initrd.systemd = {
    enable = true;
    emergencyAccess = true;
  };
  */

  # Note: crypttab configuration requires running this after installation:
  # $ sudo systemd-cryptenroll --tpm2-device=auto /dev/<root-partition>
  # This binds LUKS to TPM2 for automatic unlock without a PIN.
}
