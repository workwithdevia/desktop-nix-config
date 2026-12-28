{...}: {
  imports = [./secrets.nix];

  my.sopsIdentity = {
    descriptor = ./age/nix.age-plugin-sshagent.identity;
    fingerprint = "SHA256:p8yptFdQAi5MeDAwsjq+xM04/D7aZW3cQk2TTfL6a/w";
  };
}
