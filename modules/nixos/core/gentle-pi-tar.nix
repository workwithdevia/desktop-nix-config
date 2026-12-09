{pkgs, ...}: {
  # gentle-pi's postinstall (npm:gentle-pi@5.2.1) only trusts /usr/bin/tar or
  # /bin/tar to unpack its gentle-ai binary; NixOS provides neither.
  systemd.tmpfiles.rules = [
    "L+ /usr/bin/tar - - - - ${pkgs.gnutar}/bin/tar"
  ];
}
