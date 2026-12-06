{pkgs, ...}: {
  programs.vscode = {
    enable = true;
    package = pkgs.vscode;
  };

  # Sin detección de escritorio (Sway), VS Code no identifica el keyring y pregunta
  # dónde guardar las credenciales. Se fuerza GNOME Keyring (libsecret).
  home.file.".vscode/argv.json".text = builtins.toJSON {
    "password-store" = "gnome-libsecret";
  };
}
