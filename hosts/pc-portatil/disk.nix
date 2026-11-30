{
  disko.devices = {
    disk = {
      main = {
        type = "disk";
        # Tu hardware-configuration usa ahci/sd_mod (SATA), no nvme → /dev/sda.
        # Verifica con `lsblk`; lo más seguro es usar /dev/disk/by-id/ata-<modelo>_<serial>
        device = "/dev/sda";
        content = {
          type = "gpt";
          partitions = {
            # Partición EFI (tu /boot es vfat → arranque UEFI, no hace falta partición BIOS)
            esp = {
              size = "512M";
              type = "EF00";
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot";
                # Mismas opciones que en tu hardware-configuration.nix
                mountOptions = ["fmask=0077" "dmask=0077"];
              };
            };
            # Swap (tu hardware-configuration tenía swapDevices). Ajusta el tamaño.
            swap = {
              size = "8G";
              content = {
                type = "swap";
                # resumeDevice = true; # solo si usas hibernación
              };
            };
            # Raíz en ext4 con el resto del disco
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
