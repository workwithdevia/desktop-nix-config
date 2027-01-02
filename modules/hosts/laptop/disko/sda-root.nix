{
  disko.devices = {
    disk = {
      main = {
        type = "disk";
        # The hardware configuration uses ahci/sd_mod (SATA), not NVMe, so this is /dev/sda.
        # Verify with `lsblk`; prefer /dev/disk/by-id/ata-<model>_<serial>.
        device = "/dev/sda";
        content = {
          type = "gpt";
          partitions = {
            # EFI partition (/boot is vfat, so this uses UEFI; no BIOS partition is needed).
            esp = {
              size = "512M";
              type = "EF00";
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot";
                # Same options as in hardware-configuration.nix.
                mountOptions = ["fmask=0077" "dmask=0077"];
              };
            };
            # Swap (hardware-configuration.nix had swapDevices). Adjust the size.
            swap = {
              size = "8G";
              content = {
                type = "swap";
                # resumeDevice = true; # Only if you use hibernation.
              };
            };
            # ext4 root using the rest of the disk.
            root = {
              size = "100%";
              content = {
                type = "filesystem";
                format = "ext4";
                mountpoint = "/";
              };
            };
          };
        };
      };
    };
  };
}
