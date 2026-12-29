{
  pkgs,
  lib,
  config,
  hostMetadata,
  ...
}: let
  waydroidUser = hostMetadata.primaryUser;
  waydroidUid = config.users.users.${waydroidUser}.uid;

  pythonEnv = pkgs.python3.withPackages (ps:
    with ps; [
      requests
      inquirerpy
      tqdm
    ]);

  xuperApk = "/var/lib/waydroid-apks/xuper.apk";
  xuperPackage = "com.xuper.netxxus";

  installMarker = "/var/lib/waydroid/.xuper-installed";
in
  lib.mkIf (hostMetadata.features.waydroid or false) {
    # ============================================================
    # Kernel
    # ============================================================

    boot = {
      kernelModules = [
        "ip_tables"
        "iptable_filter"
        "iptable_nat"
        "iptable_mangle"
        "v4l2loopback"
      ];

      extraModulePackages = [config.boot.kernelPackages.v4l2loopback];

      # exclusive_caps=1 is REQUIRED for Google Meet/Chrome to detect the camera.
      extraModprobeConfig = ''
        options v4l2loopback exclusive_caps=1 card_label="DroidCam"
      '';

      #boot.kernelPackages = pkgs.linuxPackages;
      kernelParams = ["psi=1"];
    };

    # ============================================================
    # Network
    # ============================================================

    networking.firewall.trustedInterfaces = [
      "waydroid0"
    ];

    networking.nat = {
      enable = true;
      internalInterfaces = [
        "waydroid0"
      ];
      externalInterface = hostMetadata.settings.waydroid.externalInterface;
    };

    # ============================================================
    # Waydroid
    # ============================================================

    virtualisation.waydroid.enable = true;

    # ------------------------------------------------------------
    # IMPORTANT:
    # Waydroid does NOT start automatically when NixOS boots.
    # Only our bootstrap starts it when needed.
    # ------------------------------------------------------------

    systemd.services.waydroid-container.wantedBy =
      lib.mkForce [];

    # ============================================================
    # Sudo
    # ============================================================

    security.sudo.extraRules = [
      {
        users = [
          waydroidUser
        ];

        commands = [
          {
            command = "/run/current-system/sw/bin/systemctl start waydroid-container.service";
            options = [
              "NOPASSWD"
            ];
          }

          {
            command = "/run/current-system/sw/bin/systemctl stop waydroid-container.service";
            options = [
              "NOPASSWD"
            ];
          }
        ];
      }
    ];

    # ============================================================
    # Waydroid bootstrap
    # ============================================================

    systemd.services.init-waydroid = {
      description = "One-time Waydroid + libhoudini + Xuper initialisation";

      wantedBy = [
        "multi-user.target"
      ];

      wants = [
        "network-online.target"
      ];

      after = [
        "network-online.target"
      ];

      # ----------------------------------------------------------
      # Run ONLY if Xuper has not yet been installed successfully.
      # ----------------------------------------------------------

      unitConfig = {
        ConditionPathExists = ["!${installMarker}" xuperApk];
      };

      path = with pkgs; [
        bash
        coreutils
        findutils
        gawk
        git
        gnugrep
        procps
        util-linux
        waydroid
        pythonEnv
      ];

      serviceConfig = {
        Type = "oneshot";

        # Keep the service in the "active" state after a successful run.
        RemainAfterExit = true;

        TimeoutStartSec = "45min";
      };

      script = ''
              set -euo pipefail

              # ==========================================================
              # Variables
              # ==========================================================

              APK="${xuperApk}"
              PACKAGE="${xuperPackage}"

              RUNTIME_DIR="/run/user/${toString waydroidUid}"
              DBUS_BUS="unix:path=$RUNTIME_DIR/bus"

              PYTHON="${pythonEnv.interpreter}"

              WAYDROID_SCRIPT="/var/lib/waydroid/waydroid_script"

              SESSION_LOG="/var/lib/waydroid/session-start.log"
              INSTALL_LOG="/var/lib/waydroid/xuper-install.log"

              # ==========================================================
              # Run commands as the primary user.
              # ==========================================================

              waydroid_user() {
                runuser -u "${waydroidUser}" -- \
                  env \
                    HOME="/home/${waydroidUser}" \
                    XDG_RUNTIME_DIR="$RUNTIME_DIR" \
                    DBUS_SESSION_BUS_ADDRESS="$DBUS_BUS" \
                    "$@"
              }

              # ==========================================================
              # Run administrative operations as root while preserving
              # the primary user's session D-Bus.
              # ==========================================================

              waydroid_root() {
                env \
                  HOME="/root" \
                  XDG_RUNTIME_DIR="$RUNTIME_DIR" \
                  DBUS_SESSION_BUS_ADDRESS="$DBUS_BUS" \
                  "$@"
              }

              # ==========================================================
              # Status
              # ==========================================================

              get_status() {
                waydroid_user waydroid status 2>/dev/null || true
              }

              # ==========================================================
              # Ensure the container is RUNNING.
              # ==========================================================

              ensure_container_running() {
                local status

                status="$(get_status)"
                status="$(printf '%s\n' "$status" | tr -d '\r')"

                if printf '%s\n' "$status" |
                  grep -Eq '^Container:[[:space:]]+RUNNING[[:space:]]*$'; then
                  return 0
                fi

                if printf '%s\n' "$status" |
                  grep -Eq '^Container:[[:space:]]+FROZEN[[:space:]]*$'; then

                  echo "==> Container FROZEN -> unfreeze"

                  waydroid_root \
                    waydroid container unfreeze || true

                  sleep 2

                  status="$(get_status)"
                  status="$(printf '%s\n' "$status" | tr -d '\r')"

                  if printf '%s\n' "$status" |
                    grep -Eq '^Container:[[:space:]]+RUNNING[[:space:]]*$'; then
                    return 0
                  fi
                fi

                echo "==> Container is not RUNNING -> restarting"

                waydroid_root \
                  waydroid container restart || true

                sleep 3

                status="$(get_status)"
                status="$(printf '%s\n' "$status" | tr -d '\r')"

                if printf '%s\n' "$status" |
                  grep -Eq '^Container:[[:space:]]+RUNNING[[:space:]]*$'; then
                  return 0
                fi

                echo "ERROR: Container could not reach RUNNING."
                echo "$status"

                return 1
              }

              # ==========================================================
              # START
              # ==========================================================

              echo "=============================================="
              echo " One-time Waydroid initialisation"
              echo "=============================================="

              # ==========================================================
              # 1. APK
              # ==========================================================

              if [ ! -f "$APK" ]; then
                echo "ERROR: APK does not exist:"
                echo "$APK"
                exit 1
              fi

              echo "==> APK:"
              echo "$APK"

              # ==========================================================
              # 2. Waydroid init
              # ==========================================================

              if [ ! -d "/var/lib/waydroid/cells" ]; then

                echo "==> Waydroid is not initialised."
                echo "==> Running waydroid init..."

                waydroid init \
                  -f \
                  -c "https://ota.waydro.id/system" \
                  -v "https://ota.waydro.id/vendor"

                echo "==> Waydroid initialised."

              else

                echo "==> Waydroid is already initialised."

              fi

              # ==========================================================
              # 3. waydroid_script
              # ==========================================================

              if [ ! -d "$WAYDROID_SCRIPT" ]; then

                echo "==> Cloning waydroid_script..."

                mkdir -p /var/lib/waydroid

                git clone \
                  "https://github.com/casualsnek/waydroid_script.git" \
                  "$WAYDROID_SCRIPT"

              else

                echo "==> waydroid_script already exists."

              fi

              cd "$WAYDROID_SCRIPT"

              # ==========================================================
              # 4. Python
              # ==========================================================

              echo "==> Python:"
              "$PYTHON" --version

              echo "==> Checking InquirerPy..."

              "$PYTHON" -c \
                'from InquirerPy import inquirer; print("InquirerPy OK")'

              # ==========================================================
              # 5. libhoudini
              # ==========================================================

              echo "==> Installing/updating libhoudini..."

              "$PYTHON" main.py install libhoudini

              echo "==> libhoudini installed successfully."

              # ==========================================================
              # 6. Configuration
              # ==========================================================

              echo "==> Configuring Waydroid..."

              waydroid prop set qemu.hw.mainkeys 1

              # ==========================================================
              # 7. User runtime
              # ==========================================================

              if [ ! -d "$RUNTIME_DIR" ]; then
                echo "ERROR: Does not exist:"
                echo "$RUNTIME_DIR"
                exit 1
              fi

              if [ ! -S "$RUNTIME_DIR/bus" ]; then
                echo "ERROR: Does not exist:"
                echo "$RUNTIME_DIR/bus"
                exit 1
              fi

              # ==========================================================
              # 8. Start the container
              # ==========================================================

              echo "==> Starting container..."

              systemctl start waydroid-container.service

              sleep 2

              # ==========================================================
              # 9. Start the session
              # ==========================================================

              STATUS="$(get_status)"
              STATUS="$(printf '%s\n' "$STATUS" | tr -d '\r')"

              if ! printf '%s\n' "$STATUS" |
                grep -Eq '^Session:[[:space:]]+RUNNING[[:space:]]*$'; then

                echo "==> Starting Waydroid session..."

                : > "$SESSION_LOG"

                waydroid_user \
                  nohup waydroid session start \
                  > "$SESSION_LOG" 2>&1 &

              else

                echo "==> Session is already RUNNING."

              fi

              # ==========================================================
              # 10. Wait for Waydroid to reach RUNNING
              # ==========================================================

              echo "==> Waiting for Session + Container..."

              READY=0

              for i in $(seq 1 90); do

                STATUS="$(get_status)"
                STATUS="$(printf '%s\n' "$STATUS" | tr -d '\r')"

                echo "[$i/90]"
                printf '%s\n' "$STATUS"

                if printf '%s\n' "$STATUS" |
                  grep -Eq '^Container:[[:space:]]+FROZEN[[:space:]]*$'; then

                  echo "==> Container FROZEN -> unfreeze"

                  waydroid_root \
                    waydroid container unfreeze || true

                  sleep 2

                  continue
                fi

                if printf '%s\n' "$STATUS" |
                  grep -Eq '^Session:[[:space:]]+RUNNING[[:space:]]*$' &&
                   printf '%s\n' "$STATUS" |
                  grep -Eq '^Container:[[:space:]]+RUNNING[[:space:]]*$'; then

                  echo "==> Session RUNNING."
                  echo "==> Container RUNNING."

                  READY=1

                  break
                fi

                sleep 2
              done

              if [ "$READY" -ne 1 ]; then

                echo "ERROR: Waydroid did not reach RUNNING."

                get_status || true

                echo "==> Session log:"
                cat "$SESSION_LOG" 2>/dev/null || true

                exit 1
              fi

              # ==========================================================
              # 11. Wait for the Android shell
              # ==========================================================

              echo "==> Waiting for Android shell..."

              SHELL_READY=0

              for i in $(seq 1 60); do

                if waydroid_root \
                  waydroid shell true >/dev/null 2>&1; then

                  SHELL_READY=1
                  break
                fi

                ensure_container_running || true

                echo "[$i/60] Android shell is not available..."

                sleep 2
              done

              if [ "$SHELL_READY" -ne 1 ]; then

                echo "ERROR: Android shell is not available."

                get_status || true

                exit 1
              fi

              echo "==> Android shell is available."

              # ==========================================================
              # 12. PackageManager
              # ==========================================================

              echo "==> Waiting for PackageManager..."

              PM_READY=0

              for i in $(seq 1 30); do

                if waydroid_root \
                  waydroid shell pm list packages >/dev/null 2>&1; then

                  PM_READY=1
                  break
                fi

                ensure_container_running || true

                echo "[$i/30] PackageManager is not available..."

                sleep 2
              done

              if [ "$PM_READY" -ne 1 ]; then

                echo "ERROR: PackageManager is not available."

                exit 1
              fi

              echo "==> PackageManager is available."

              # ==========================================================
              # 13. Check Xuper
              # ==========================================================

              echo "==> Checking $PACKAGE..."

              PACKAGE_PATH="$(
                waydroid_root \
                  waydroid shell pm path "$PACKAGE" 2>/dev/null |
                grep '^package:' |
                head -n 1 ||
                true
              )"

              if [ -n "$PACKAGE_PATH" ]; then

                case "$PACKAGE_PATH" in

                  package:/data/*)

                    echo "==> Xuper is already installed:"
                    echo "$PACKAGE_PATH"

                    ;;

                  package:/system/*)

                    echo "ERROR: Xuper is installed as a SYSTEM APP."
                    echo "$PACKAGE_PATH"

                    exit 1

                    ;;

                  *)

                    echo "ERROR: Unexpected path:"
                    echo "$PACKAGE_PATH"

                    exit 1

                    ;;
                esac

              else

                # ========================================================
                # 14. INSTALL XUPER
                # ========================================================

                echo "==> Xuper is not installed."
                echo "==> Installing as ${waydroidUser}..."

                rm -f "$INSTALL_LOG"

                if ! waydroid_user \
                  waydroid app install "$APK" \
                  >"$INSTALL_LOG" 2>&1; then

                  echo "ERROR: waydroid app install failed."

                  cat "$INSTALL_LOG"

                  exit 1
                fi

                echo "==> Installation complete."

                cat "$INSTALL_LOG"

              fi

              # ==========================================================
              # 15. Final verification
              # ==========================================================

              echo "==> Final verification..."

              PACKAGE_PATH="$(
                waydroid_root \
                  waydroid shell pm path "$PACKAGE" 2>/dev/null |
                grep '^package:' |
                head -n 1 ||
                true
              )"

              if [ -z "$PACKAGE_PATH" ]; then

                echo "ERROR: Android does not register:"
                echo "$PACKAGE"

                echo "==> Diagnostics:"

                waydroid_root \
                  waydroid shell dumpsys package "$PACKAGE" \
                  2>/dev/null ||
                  true

                exit 1
              fi

              # ==========================================================
              # 16. Confirm it is in /data
              # ==========================================================

              case "$PACKAGE_PATH" in

                package:/data/*)

                  echo "=============================================="
                  echo " XUPER INSTALLED SUCCESSFULLY"
                  echo "=============================================="
                  echo "Package : $PACKAGE"
                  echo "Path    : $PACKAGE_PATH"
                  echo "=============================================="

                  ;;

                package:/system/*)

                  echo "ERROR: Xuper was left as a SYSTEM APP:"
                  echo "$PACKAGE_PATH"

                  exit 1
                  ;;

                *)

                  echo "ERROR: Unexpected path:"
                  echo "$PACKAGE_PATH"

                  exit 1
                  ;;

              esac

              # ==========================================================
              # 17. MARK INSTALLATION COMPLETE
              #
              # From now on, init-waydroid will NOT run automatically
              # on future boots.
              # ==========================================================

              echo "==> Marking installation complete..."

              mkdir -p /var/lib/waydroid

              cat > "${installMarker}" <<EOF
        package=$PACKAGE
        apk=$APK
        installed=$(date -Iseconds)
        EOF

              chmod 644 "${installMarker}"

              echo "==> Marker created:"
              echo "    ${installMarker}"

              # ==========================================================
              # 18. Stop the session
              # ==========================================================

              echo "==> Stopping Waydroid session..."

              waydroid_user \
                waydroid session stop \
                || true

              sleep 2

              # ==========================================================
              # 19. Stop the container
              # ==========================================================

              echo "==> Stopping container..."

              systemctl stop waydroid-container.service

              sleep 2

              echo
              echo "=============================================="
              echo " Bootstrap complete"
              echo "=============================================="
              echo " Xuper installed in /data"
              echo " Waydroid stopped"
              echo " The bootstrap will not run again"
              echo " automatically."
              echo "=============================================="
      '';
    };
  }
