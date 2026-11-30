{
  config,
  pkgs,
  inputs,
  lib,
  ...
}: let
  duxcalendarPackage = (inputs.duxcalendar.lib.mkDcal pkgs).overrideAttrs (_: {
    vendorHash = "sha256-0dhVy8BNTRrNo1cFAVlR80yaUMqa2PCNbx4cYl04g9g=";
  });
in {
  imports = [
    inputs.duxcalendar.homeModules.dux-calendar
  ];

  programs.dux-calendar = {
    enable = true;

    package = duxcalendarPackage;

    systemd = {
      enable = true;
      target = "graphical-session.target";
    };

    settings = {
      remindersEnabled = true;
      use24HourClock = true;
      defaultReminderMinutes = 10;
      snoozeMinutes = 5;
    };
  };
}
