{
  xdg.configFile."dankcal/ui-settings.json".text = builtins.toJSON {
    remindersEnabled = true;
    use24HourClock = true;
    defaultReminderMinutes = 10;
    snoozeMinutes = 5;
  };
}
