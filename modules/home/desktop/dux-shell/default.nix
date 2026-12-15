{
  lib,
  pkgs,
  ...
}: let
  cheatsheetDir = ./config/cheatsheets;
  # Cada <app>.json de config/cheatsheets se enlaza solo en ~/.config/dms/cheatsheets.
  # El nombre del archivo debe coincidir con lo que imprime get_app.sh de Sway.
  cheatsheets =
    lib.filterAttrs
    (name: type: type == "regular" && lib.hasSuffix ".json" name)
    (builtins.readDir cheatsheetDir);
in {
  home.file =
    {
      # Dux Shell configuration
      ".local/state/dms/session.json".source = ./config/session.json;
      ".config/dms/settings.json".source = ./config/settings.json;
      ".config/dms/plugins_settings.json".source = ./config/plugins_settings.json;
    }
    // lib.mapAttrs'
    (name: _:
      lib.nameValuePair ".config/dms/cheatsheets/${name}" {
        source = cheatsheetDir + "/${name}";
      })
    cheatsheets;

  # Treat the SSH-agent preference as declarative state. This merges only the
  # Bitwarden setting and preserves every other DMS plugin preference. It is
  # re-applied on Home Manager activation, so a previous persisted `false`
  # cannot silently leave the SSH agent disabled after deployment.
  home.activation.enableBitwardenDankbarSshAgent = lib.hm.dag.entryAfter ["writeBoundary"] ''
    set -euo pipefail

    settings="$HOME/.config/DankMaterialShell/plugin_settings.json"
    settings_dir="$(dirname "$settings")"
    install -d -m 0700 "$settings_dir"
    temporary="$(mktemp "$settings.XXXXXX")"

    if [ -s "$settings" ]; then
      ${pkgs.jq}/bin/jq '.bitwarden = ((.bitwarden // {}) + { sshAgentEnabled: true })' \
        "$settings" > "$temporary"
    else
      printf '%s\n' '{"bitwarden":{"sshAgentEnabled":true}}' > "$temporary"
    fi

    chmod 0600 "$temporary"
    mv -f "$temporary" "$settings"
  '';
}
