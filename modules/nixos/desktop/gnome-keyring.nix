# GNOME Keyring for securely storing OAuth credentials
{
  services.gnome.gnome-keyring.enable = true;
  security.pam.services.login.enableGnomeKeyring = true;
}
