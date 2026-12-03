{
  apiKeyPath,
  saladApiKeyPath,
  lib,
  writeShellApplication,
  python3,
  hashcat,
  curl,
}:
writeShellApplication {
  name = "gpu-remote";
  runtimeInputs = [curl python3 hashcat];
  text = ''
    export RUNPOD_API_KEY_FILE=${lib.escapeShellArg apiKeyPath}
    export SALAD_API_KEY_FILE=${lib.escapeShellArg saladApiKeyPath}
    exec python3 ${./app.py} "$@"
  '';
}
