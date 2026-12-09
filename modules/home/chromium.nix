# modules/home/chromium.nix  (Home Manager)
{pkgs, ...}: {
  programs.chromium = {
    enable = true;
    package = pkgs.ungoogled-chromium.override {commandLineArgs = ["--ozone-platform=wayland"];};

    commandLineArgs = [
      # Almacén de contraseñas: GNOME Keyring (libsecret). Bajo Sway Chromium no detecta
      # el escritorio y usaría el almacén básico o pediría crear uno.
      "--password-store=gnome-libsecret"

      # Wayland nativo (evita pasar por XWayland)
      "--ozone-platform-hint=auto"

      # GPU. Si ves artefactos gráficos o cuelgues, quita estas de a una
      "--ignore-gpu-blocklist"
      "--enable-gpu-rasterization"
      "--enable-zero-copy"

      # Decodificación de video por hardware (VA-API). Necesita drivers VA-API
      # en el sistema (ver nixos-chromium.nix). Verifica en chrome://gpu.
      # Si no se activa, prueba añadir: --use-gl=angle --use-angle=gl
      "--enable-features=AcceleratedVideoDecodeLinuxGL,AcceleratedVideoDecodeLinuxZeroCopyGL"

      # Menos trabajo en segundo plano, sin costo de velocidad
      "--disable-component-update"
      "--disable-domain-reliability"
      "--no-pings"

      # SOLO si vas justo de RAM (cuestan velocidad con muchas pestañas):
      # "--process-per-site"
      # "--renderer-process-limit=4"
    ];

    # Con ungoogled-chromium, si no aparecen tras reiniciar, revisa chrome://extensions
    extensions = [
      {id = "dbepggeogbaibhgnhhndojpepiihcmeb";} # Vimium
      {id = "ddkjiahejlhfcafbddmgiahcphecmpfh";} # uBlock Origin Lite (MV3)
      {id = "nngceckbapebfimnlniiiahkandclblb";} # Bitwarden
    ];
  };
}
