# GNOME Keyring: default secret store (libsecret) + Seahorse to manage it.
{
  my.persistence = {
    directories = [".local/share/keyrings"];
    requiredMounts = [".local/share/keyrings"];
  };

  services.gnome.gnome-keyring.enable = true;
  programs.seahorse.enable = true;

  # The "login" keyring is unlocked with the session password via PAM.
  security.pam.services = {
    login.enableGnomeKeyring = true;
    greetd.enableGnomeKeyring = true;
  };
}
