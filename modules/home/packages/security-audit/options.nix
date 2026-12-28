{lib, ...}: {
  options.my.security = {
    runpodReadOnlyApi.enable =
      lib.mkEnableOption "read-only Runpod account and catalog queries";
    saladReadOnlyApi.enable =
      lib.mkEnableOption "read-only Salad GPU catalog and pricing queries";
    enableC2Frameworks =
      lib.mkEnableOption "C2 frameworks (none are currently packaged)";
  };
}
