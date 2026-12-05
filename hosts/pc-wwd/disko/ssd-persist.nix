{
  # Mount /persist in the initial ramdisk.
  fileSystems."/persist".neededForBoot = true;

  disko.devices = {
    # Patriot Burst Elite 240GB SATA SSD.
    disk.ssd = {
      type = "disk";

      device = "/dev/disk/by-id/ata-Patriot_Burst_Elite_240GB_PBESBBA241028D09353";

      content = {
        type = "gpt";

        partitions = {
          crypt = {
            size = "100%";
            type = "8309"; # Linux LUKS

            content = {
              type = "luks";
              name = "persist-crypt";

              settings = {
                allowDiscards = true;
                bypassWorkqueues = true;
              };

              # Explicit LUKS2 formatting.
              extraFormatArgs = ["--type" "luks2"];

              # Interactive password, no plaintext keyfile.
              askPassword = true;
              initrdUnlock = true;

              # LUKS contains the LVM physical volume.
              # allowDiscards remains disabled by default.
              content = {
                type = "lvm_pv";
                vg = "persistvg";
              };
            };
          };
        };
      };
    };

    # Logical volumes inside the encrypted container.
    lvm_vg.persistvg = {
      type = "lvm_vg";

      lvs = {
        swap = {
          size = "16G";

          content = {
            type = "swap";
            priority = 1;
          };
        };

        persist = {
          size = "100%FREE";

          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/persist";
            mountOptions = ["noatime"];
          };
        };
      };
    };
  };
}
