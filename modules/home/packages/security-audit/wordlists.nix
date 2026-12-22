# Wordlists fijadas por revisión, expuestas en ~/.local/share/wordlists.
{
  config,
  pkgs,
  ...
}: let
  github = owner: repo: rev: hash:
    pkgs.fetchFromGitHub {inherit owner repo rev hash;};

  wordlists = pkgs.linkFarm "security-audit-wordlists" {
    seclists = "${pkgs.seclists}/share/wordlists/seclists";
    "rockyou.txt" = "${pkgs.rockyou}/share/wordlists/rockyou.txt";
    onelistforall =
      github "six2dez" "OneListForAll"
      "32292ee62433c246826946824471d9b878b016c8"
      "sha256-0z0PR/1E2VxxC4H/I5Zg1mrbwaJoX1VkyOYeQuKNAjk=";
    fuzzdb =
      github "fuzzdb-project" "fuzzdb"
      "5656ab25dc6bb43bae32236fab775658a90d7380"
      "sha256-7AORrXi443+VK5lbgcjqW4QS7asbXu/dCKj8uCMC0PY=";
    payloads =
      github "swisskyrepo" "PayloadsAllTheThings"
      "22a2a5f0a3016efd5ecf83d77512d5db2d01ce0a"
      "sha256-Z2KNJaMxjT1nLy+A8qa5tOC69PJ+/z90Z4VIOfM1u+E=";
  };
in {
  xdg.dataFile."wordlists".source = wordlists;
  home.sessionVariables.WORDLISTS = "${config.xdg.dataHome}/wordlists";
}
