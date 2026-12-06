# GNOME Keyring: almacén de secretos por defecto (libsecret) + Seahorse para administrarlo.
{
  services.gnome.gnome-keyring.enable = true;
  programs.seahorse.enable = true;

  # El keyring "login" se desbloquea con la contraseña de sesión vía PAM.
  security.pam.services = {
    login.enableGnomeKeyring = true;
    greetd.enableGnomeKeyring = true;
  };
}
