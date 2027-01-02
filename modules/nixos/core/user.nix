{pkgs, ...}: let
  python315 = pkgs.python315.overrideAttrs (old: {
    passthru =
      old.passthru
      // {
        doc = old.passthru.doc.overrideAttrs (doc: {
          # The Sphinx hook runs from the source root, so prefix the Doc-relative scorer path.
          postPatch =
            (doc.postPatch or "")
            + ''
              substituteInPlace Doc/conf.py \
                --replace-fail \
                'html_search_scorer = "tools/static/search_scorer.js"' \
                'html_search_scorer = "Doc/tools/static/search_scorer.js"'
            '';
        });
      };
  });
in {
  users.defaultUserShell = pkgs.zsh;
  programs.zsh.enable = true;

  environment.systemPackages = [
    pkgs.git
    pkgs.neovim
    python315
  ];
}
