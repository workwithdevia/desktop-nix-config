{
  config,
  lib,
  pkgs,
  ...
}: let
  chromium = pkgs.ungoogled-chromium.override {
    enableWideVine = true;
  };

  extensions = [
    {
      id = "dbepggeogbaibhgnhhndojpepiihcmeb";
      label = "Vimium";
    }
    {
      id = "ddkjiahejlhfcafbddmgiahcphecmpfh";
      label = "uBlock Origin Lite";
    }
  ];

  bitwardenId = "nngceckbapebfimlnniiiahkandclblb";

  updateUrl = "https://clients2.google.com/service/update2/crx";

  syncChromiumExtensions = pkgs.writeShellApplication {
    name = "sync-chromium-extensions";

    runtimeInputs = [
      pkgs.curl
      pkgs.python3
      pkgs.coreutils
    ];

    text = ''
      set -euo pipefail

      export SSL_CERT_FILE="${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt"

      CONFIG_HOME="${config.xdg.configHome}"
      DATA_HOME="${config.xdg.dataHome}"

      PROFILE_DIR="$CONFIG_HOME/chromium"
      CRX_DIR="$DATA_HOME/ungoogled-chromium/extensions"
      DESCRIPTOR_DIR="$PROFILE_DIR/External Extensions"

      UPDATE_URL="${updateUrl}"
      CHROMIUM_VERSION="${chromium.version}"

      mkdir -p "$CRX_DIR" "$DESCRIPTOR_DIR"

      sync_extension() {
        local id="$1"
        local label="$2"
        local metadata=""
        local status=""
        local version=""
        local codebase=""
        local current_version=""
        local crx_file=""
        local descriptor_file=""
        local tmp_crx=""
        local tmp_descriptor=""
        local valid_crx=0

        echo
        echo "=========================================="
        echo "Extension: $label"
        echo "ID: $id"
        echo "=========================================="

        if [[ ! "$id" =~ ^[a-p]{32}$ ]]; then
          echo "ERROR: Invalid identifier."
          return 0
        fi

        crx_file="$CRX_DIR/$id.crx"
        descriptor_file="$DESCRIPTOR_DIR/$id.json"

        # Query Google.
        if ! metadata="$(
          curl \
            --fail \
            --silent \
            --show-error \
            --location \
            --get \
            --retry 3 \
            --retry-delay 1 \
            --connect-timeout 15 \
            --max-time 90 \
            --data-urlencode "response=updatecheck" \
            --data-urlencode "prodversion=$CHROMIUM_VERSION" \
            --data-urlencode "acceptformat=crx2,crx3" \
            --data-urlencode "x=id=$id&installsource=ondemand&uc" \
            "$UPDATE_URL" |
          python3 -c '
      import sys
      import xml.etree.ElementTree as ET

      wanted_id = sys.argv[1]

      try:
          root = ET.fromstring(sys.stdin.read())
      except ET.ParseError as exc:
          raise SystemExit(f"Invalid XML: {exc}")

      apps = [
          e for e in root.iter()
          if e.tag.rsplit("}", 1)[-1] == "app"
          and e.attrib.get("appid") == wanted_id
      ]

      if not apps:
          raise SystemExit("Google did not return the extension")

      app = apps[0]

      if app.attrib.get("status") != "ok":
          raise SystemExit(
              "Google answered app status="
              + app.attrib.get("status", "unknown")
          )

      checks = [
          e for e in list(app)
          if e.tag.rsplit("}", 1)[-1] == "updatecheck"
      ]

      if not checks:
          raise SystemExit("No updatecheck received")

      check = checks[0]
      status = check.attrib.get("status", "")

      if status == "noupdate":
          print("noupdate")
          sys.exit(0)

      if status != "ok":
          raise SystemExit(f"updatecheck status={status}")

      version = check.attrib.get("version", "")
      codebase = check.attrib.get("codebase", "")

      if not version or not codebase:
          raise SystemExit("Incomplete download metadata")

      if not codebase.startswith("https://"):
          raise SystemExit("Invalid HTTPS URL")

      print(f"ok\t{version}\t{codebase}")
          ' "$id"
        )"; then
          echo "NOTICE: Could not query $label."
          echo "Keeping the previous installation."
          return 0
        fi

        IFS=$'\t' read -r status version codebase <<< "$metadata"

        # Read the existing descriptor.
        if [[ -f "$descriptor_file" ]]; then
          current_version="$(
            python3 - "$descriptor_file" <<'PY'
      import json
      import sys

      try:
          with open(sys.argv[1], encoding="utf-8") as f:
              value = json.load(f).get("external_version", "")

          print(value if isinstance(value, str) else "")
      except (OSError, ValueError, TypeError):
          print("")
      PY
          )"
        fi

        # Validate the existing CRX.
        if [[ -s "$crx_file" ]] &&
          python3 - "$crx_file" <<'PY'
      import sys

      with open(sys.argv[1], "rb") as f:
          valid = f.read(4) == b"Cr24"

      raise SystemExit(0 if valid else 1)
      PY
        then
          valid_crx=1
        fi

        if [[ "$status" == "noupdate" ]]; then
          if [[ "$valid_crx" -eq 1 && -f "$descriptor_file" ]]; then
            echo "No changes: $label ($current_version)"
          else
            echo "NOTICE: There is no valid local download."
          fi

          return 0
        fi

        echo "Available version: $version"

        if [[ "$current_version" == "$version" &&
              "$valid_crx" -eq 1 ]]; then
          echo "No changes: $label ($version)"
        else
          echo "Downloading $label..."

          tmp_crx="$(mktemp "$CRX_DIR/$id.XXXXXX")"

          if ! curl \
              --fail \
              --silent \
              --show-error \
              --location \
              --retry 3 \
              --retry-delay 1 \
              --connect-timeout 15 \
              --max-time 180 \
              "$codebase" \
              --output "$tmp_crx"; then

            rm -f "$tmp_crx"
            echo "NOTICE: Failed to download $label."
            return 0
          fi

          if ! python3 - "$tmp_crx" <<'PY'
      import sys

      with open(sys.argv[1], "rb") as f:
          if f.read(4) != b"Cr24":
              raise SystemExit("Invalid CRX")
      PY
          then
            rm -f "$tmp_crx"
            echo "NOTICE: Invalid CRX for $label."
            return 0
          fi

          chmod 0644 "$tmp_crx"
          mv -f "$tmp_crx" "$crx_file"
        fi

        # Create the CRX descriptor.
        tmp_descriptor="$(
          mktemp "$DESCRIPTOR_DIR/$id.XXXXXX"
        )"

        python3 - \
          "$tmp_descriptor" \
          "$crx_file" \
          "$version" <<'PY'
      import json
      import sys

      path, crx, version = sys.argv[1:]

      with open(path, "w", encoding="utf-8") as f:
          json.dump(
              {
                  "external_crx": crx,
                  "external_version": version,
              },
              f,
              indent=2,
          )
          f.write("\n")
      PY

        chmod 0644 "$tmp_descriptor"
        mv -f "$tmp_descriptor" "$descriptor_file"

        echo "Prepared: $label ($version)"
      }

      # Synchronize the locally downloaded extensions.
      ${lib.concatMapStringsSep "\n" (
          extension: "sync_extension ${lib.escapeShellArg extension.id} ${lib.escapeShellArg extension.label}"
        )
        extensions}

      # Delegate Bitwarden to the native Chromium updater.
      echo
      echo "=========================================="
      echo "Configuring Bitwarden"
      echo "=========================================="

      tmp_descriptor="$(
        mktemp "$DESCRIPTOR_DIR/${bitwardenId}.XXXXXX"
      )"

      python3 - "$tmp_descriptor" "$UPDATE_URL" <<'PY'
      import json
      import sys

      path, update_url = sys.argv[1:]

      with open(path, "w", encoding="utf-8") as f:
          json.dump(
              {
                  "external_update_url": update_url
              },
              f,
              indent=2,
          )
          f.write("\n")
      PY

      chmod 0644 "$tmp_descriptor"

      mv -f \
        "$tmp_descriptor" \
        "$DESCRIPTOR_DIR/${bitwardenId}.json"

      echo "Bitwarden configured through external_update_url."
      echo "Chromium will manage its installation and updates."

      echo
      echo "=========================================="
      echo "Synchronization finished."
      echo "=========================================="
    '';
  };
in {
  programs.chromium = {
    enable = true;
    package = chromium;

    commandLineArgs = [
      "--password-store=gnome-libsecret"

      "--ozone-platform=wayland"
      "--ozone-platform-hint=auto"

      "--ignore-gpu-blocklist"
      "--enable-gpu-rasterization"
      "--enable-zero-copy"
      "--enable-widevine"
      "--enable-features=AcceleratedVideoDecodeLinuxGL,AcceleratedVideoDecodeLinuxZeroCopyGL"

      "--disable-component-update"
      "--disable-domain-reliability"
      "--no-pings"
    ];
  };

  # Synchronization during Home Manager activation.
  home.activation.syncChromiumExtensions = lib.hm.dag.entryAfter ["writeBoundary"] ''
    if ! ${syncChromiumExtensions}/bin/sync-chromium-extensions; then
      echo "WARNING: Chromium synchronization failed."
      echo "Home Manager will continue with the activation."
    fi
  '';

  systemd.user.services.chromium-extension-sync = {
    Unit.Description = "Synchronize Ungoogled Chromium extensions";

    Service = {
      Type = "oneshot";
      ExecStart = "${syncChromiumExtensions}/bin/sync-chromium-extensions";
    };
  };

  systemd.user.timers.chromium-extension-sync = {
    Unit.Description = "Daily check of Chromium extensions";

    Timer = {
      OnCalendar = "daily";
      Persistent = true;
      RandomizedDelaySec = "30m";
      Unit = "chromium-extension-sync.service";
    };

    Install.WantedBy = ["timers.target"];
  };
}
