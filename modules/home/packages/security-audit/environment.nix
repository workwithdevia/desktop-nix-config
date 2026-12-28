{pkgs, ...}: {
  home.sessionVariables = {
    # Wordlist path for ffuf, gobuster, etc.
    SECLISTS = "${pkgs.seclists}/share/wordlists/seclists";
    # pocl is installed in the user profile, not in /run/opengl-driver,
    # so the ICD loader does not find it without this variable.
    OCL_ICD_VENDORS = "${pkgs.pocl}/etc/OpenCL/vendors/";
  };
}
