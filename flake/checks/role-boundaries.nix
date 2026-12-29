# Each host builds exactly its declared profiles, with the right scope.
{
  pkgs,
  lib,
  nixosConfigurations,
  hostMetadata,
  declarations,
  discover,
  homeManager,
  sopsModule,
}: let
  # Fake user used to evaluate package modules in isolation.
  username = "check-user";

  hostsWithSecrets =
    builtins.filter (name: builtins.pathExists (declarations + "/hosts/${name}/secrets.yaml"))
    (builtins.attrNames hostMetadata);
  secretsFile =
    if hostsWithSecrets == []
    then pkgs.writeText "empty-secrets.yaml" "{}\n"
    else declarations + "/hosts/${builtins.head hostsWithSecrets}/secrets.yaml";

  evaluateHome = modules:
    homeManager.lib.homeManagerConfiguration {
      inherit pkgs;
      extraSpecialArgs.hostMetadata = {};
      modules =
        [sopsModule]
        ++ modules
        ++ [
          {
            home = {
              inherit username;
              homeDirectory = "/home/${username}";
              stateVersion = "26.11";
            };
            sops = {
              defaultSopsFile = secretsFile;
              age.sshKeyPaths = ["/etc/ssh/ssh_host_ed25519_key"];
            };
          }
        ];
    };

  packageNames = packages: lib.unique (map lib.getName packages);
  homePackages = module: packageNames (evaluateHome [module]).config.home.packages;
  defaults = homePackages {};
  profilePackages = module:
    builtins.filter (package: !(builtins.elem package defaults)) (homePackages module);

  commonPackages = profilePackages ../../modules/home/packages;
  modePackages =
    lib.mapAttrs (_: profile: profilePackages {imports = profile.home;})
    discover.profiles;

  auditTools = map lib.getName [
    pkgs.aflplusplus
    pkgs.kube-linter
    pkgs.kube-score
    (pkgs.callPackage ../../modules/home/packages/security-audit/gpu-remote/package.nix {
      apiKeyPath = "/run/secrets/runpod-api-key";
      saladApiKeyPath = "/run/secrets/salad-api-key";
    })
  ];

  labFiles = [
    "containers/systemd/security-audit-lab.network"
    "containers/systemd/security-audit-juice-shop.container"
    "containers/systemd/security-audit-dvwa.container"
  ];

  checkHost = hostName: host: let
    meta = hostMetadata.${hostName};
    inherit (meta.profiles) build default;

    require = condition: message: condition || throw "${hostName}: ${message}";

    configOf = profile:
      if profile == default
      then host.config
      else host.config.specialisation.${profile}.configuration;

    systemPackages = profile: lib.sort builtins.lessThan (packageNames (configOf profile).environment.systemPackages);

    checkProfile = profile: let
      config = configOf profile;
      home = config.home-manager.users.${meta.primaryUser};
      packages = packageNames home.home.packages;
      audit = profile == "SecurityAudit";
      granted = home.my.user.featureSecrets.gpuRemote or [];
    in
      require (lib.hasSuffix "-${profile}" config.system.nixos.label) "wrong label for ${profile}"
      && require (home.home.activationPackage.drvPath != null) "${profile} has no activation package"
      && require (lib.all (p: builtins.elem p packages) (commonPackages ++ modePackages.${profile})) "${profile} is missing packages"
      && require (lib.all (p: builtins.elem p packages == audit) auditTools) "local-analysis tools must be exclusive to SecurityAudit"
      && require (lib.all (f: builtins.hasAttr f home.xdg.configFile == audit) labFiles) "lab Quadlets must be exclusive to SecurityAudit"
      && require (lib.all (s: builtins.hasAttr s home.sops.secrets == (audit && builtins.elem s granted)) ["runpod-api-key" "salad-api-key"]) "wrong provider key scope in ${profile}"
      && require ((home ? my && home.my ? security && home.my.security ? enableC2Frameworks) == audit) "wrong C2 flag scope in ${profile}"
      && require (systemPackages profile == systemPackages default) "system packages differ in ${profile}";
  in
    require (builtins.attrNames host.config.specialisation == lib.sort builtins.lessThan (lib.remove default build)) "specialisations do not match profiles.build"
    && require (lib.all (p: builtins.elem p (systemPackages default) == meta.features.winapps) ["winapps" "winapps-launcher"]) "wrong WinApps scope"
    && lib.all checkProfile build;

  disjoint = left: right: lib.intersectLists left right == [];

  providerEnabled =
    (evaluateHome [
      ../../modules/home/packages/security-audit
      {
        my.security.runpodReadOnlyApi.enable = true;
        my.security.saladReadOnlyApi.enable = true;
      }
    ]).config;

  sets = builtins.attrValues modePackages;
in
  assert lib.all (name: checkHost name nixosConfigurations.${name}) (builtins.attrNames nixosConfigurations);
  assert providerEnabled.sops.secrets ? "runpod-api-key" && providerEnabled.sops.secrets ? "salad-api-key";
  assert !providerEnabled.my.security.enableC2Frameworks;
  assert lib.all (a:
    lib.all (b: a == b || disjoint modePackages.${a} modePackages.${b})
    (builtins.attrNames modePackages))
  (builtins.attrNames modePackages)
  || throw "two work profiles share a package";
  assert lib.all (disjoint commonPackages) sets || throw "a package is shared by Common and a work mode";
  assert builtins.elem "podman-compose" modePackages.Development
  && !(builtins.elem "podman-compose" (modePackages.Design ++ modePackages.SecurityAudit))
  || throw "podman-compose must be exclusive to Development";
    pkgs.runCommand "work-mode-role-boundaries" {} ''
      touch "$out"
    ''
