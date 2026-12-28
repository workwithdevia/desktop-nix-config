{
  lib,
  hostMetadata,
  ...
}:
lib.mkIf hostMetadata.features.embeddedUdev {
  services.udev = {
    enable = true;
    extraRules = ''
      # CH340 USB Serial (ESP32)
      SUBSYSTEM=="usb", ATTRS{idVendor}=="1a86", ATTRS{idProduct}=="7523", MODE="0666", GROUP="dialout"
      SUBSYSTEM=="usb-serial", DRIVER=="ch341-uart", MODE="0666", GROUP="dialout"
      KERNEL=="ttyUSB*", SUBSYSTEMS=="usb", ATTRS{idVendor}=="1a86", ATTRS{idProduct}=="7523", MODE="0666", GROUP="dialout"

      # Picoprobe CMSIS-DAP
      SUBSYSTEM=="usb", ATTRS{idVendor}=="2e8a", ATTRS{idProduct}=="000c", MODE="0666", GROUP="dialout"
      SUBSYSTEM=="usb", ATTRS{idVendor}=="2e8a", ATTRS{idProduct}=="0003", MODE="0666"
      ATTRS{idVendor}=="2e8a", ATTRS{idProduct}=="000c", MODE="0666", GROUP="plugdev"

      # DirtyJTAG (1209:c0ca)
      SUBSYSTEM=="usb", ATTRS{idVendor}=="1209", ATTRS{idProduct}=="c0ca", MODE="0666", GROUP="dialout"
      SUBSYSTEM=="usb", ATTRS{idVendor}=="1209", ATTRS{idProduct}=="c0ca", TAG+="uaccess"
    '';
  };
}
