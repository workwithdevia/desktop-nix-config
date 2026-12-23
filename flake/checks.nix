{
  pkgs,
  lib,
  nixosConfigurations,
  hostMetadata,
  mkHost,
  discover,
  homeManager,
  sopsModule,
}: let
  # Usuario ficticio para evaluar módulos de paquetes aislados.
  username = "check-user";

  workModes = [
    "Development"
    "Design"
    "SecurityAudit"
  ];

  defaultWorkMode = host: let
    specialisationNames =
      builtins.attrNames host.config.specialisation;

    baseModes =
      builtins.filter
      (mode: !(builtins.elem mode specialisationNames))
      workModes;
  in
    if builtins.length baseModes == 1
    then builtins.head baseModes
    else
      throw ''
        Invalid work-mode configuration.

        Expected exactly one base profile among:
        ${builtins.concatStringsSep ", " workModes}

        Found specialisations:
        ${builtins.concatStringsSep ", " specialisationNames}
      '';

  roleConfiguration = host: role:
    if !(builtins.elem role workModes)
    then throw "Unknown work profile: ${role}"
    else if role == defaultWorkMode host
    then host.config
    else host.config.specialisation.${role}.configuration;

  homeUser = host: role: let
    inherit ((roleConfiguration host role).home-manager) users;
  in
    users.${builtins.head (builtins.attrNames users)};

  packageNames = packages:
    lib.unique (map lib.getName packages);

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
              defaultSopsFile = ../hosts/desktop/secrets.yaml;
              age.sshKeyPaths = ["/etc/ssh/ssh_host_ed25519_key"];
            };
          }
        ];
    };

  evaluateHomePackages = module:
    packageNames (evaluateHome [module]).config.home.packages;

  homeManagerDefaults = evaluateHomePackages {};

  profilePackages = module:
    builtins.filter (
      package: !(builtins.elem package homeManagerDefaults)
    ) (evaluateHomePackages module);

  commonPackages = profilePackages ../modules/home/packages;

  modePackages =
    lib.mapAttrs (_: profilePackages)
    (import ../modules/roles/common/work-profile-packages.nix);

  checkRoleBoundaries = hostName: host: let
    defaultRole = defaultWorkMode host;

    specialisationNames =
      builtins.attrNames host.config.specialisation;

    expectedSpecialisations =
      builtins.filter
      (role: role != defaultRole)
      workModes;

    developmentConfig =
      roleConfiguration host "Development";

    designConfig =
      roleConfiguration host "Design";

    securityAuditConfig =
      roleConfiguration host "SecurityAudit";

    developmentHome =
      homeUser host "Development";

    designHome =
      homeUser host "Design";

    securityAuditHome =
      homeUser host "SecurityAudit";

    developmentHomePackages =
      packageNames developmentHome.home.packages;

    designHomePackages =
      packageNames designHome.home.packages;

    securityAuditHomePackages =
      packageNames securityAuditHome.home.packages;

    developmentSystemPackages =
      packageNames developmentConfig.environment.systemPackages;

    designSystemPackages =
      packageNames designConfig.environment.systemPackages;

    developmentOnlyPackages = modePackages.Development;
    designOnlyPackages = modePackages.Design;
    securityAuditOnlyPackages = modePackages.SecurityAudit;

    setsAreDisjoint = left: right:
      lib.intersectLists left right == [];

    hasAllPackages = available: required:
      builtins.all
      (package: builtins.elem package available)
      required;

    hasNoPackages = available: forbidden:
      builtins.all
      (package: !(builtins.elem package available))
      forbidden;

    winAppsPackages = [
      "winapps"
      "winapps-launcher"
    ];

    gpuRemotePackage =
      pkgs.callPackage
      ../modules/home/packages/security-audit/gpu-remote/package.nix
      {
        apiKeyPath = "/run/secrets/runpod-api-key";
        saladApiKeyPath = "/run/secrets/salad-api-key";
      };

    additionalSecurityAuditPackages = map lib.getName [
      pkgs.aflplusplus
      pkgs.kube-linter
      pkgs.kube-score
      gpuRemotePackage
    ];

    labConfigFiles = [
      "containers/systemd/security-audit-lab.network"
      "containers/systemd/security-audit-juice-shop.container"
      "containers/systemd/security-audit-dvwa.container"
    ];

    hasLabConfig = home:
      builtins.all
      (file: builtins.hasAttr file home.xdg.configFile)
      labConfigFiles;

    hasNoLabConfig = home:
      !(hasLabConfig home);

    hasRunpodSecret = home:
      builtins.hasAttr "runpod-api-key" home.sops.secrets;

    hasSaladSecret = home:
      builtins.hasAttr "salad-api-key" home.sops.secrets;

    hasC2Flag = home:
      builtins.hasAttr "my" home
      && builtins.hasAttr "security" home.my
      && builtins.hasAttr "enableC2Frameworks" home.my.security;

    providerEnabledHome =
      (evaluateHome [
        ../modules/home/packages/security-audit
        {
          my.security.runpodReadOnlyApi.enable = true;
          my.security.saladReadOnlyApi.enable = true;
        }
      ]).config;
  in
    assert defaultRole
    == "Development"
    || defaultRole == "Design"
    || defaultRole == "SecurityAudit";
    assert lib.sort builtins.lessThan specialisationNames
    == lib.sort builtins.lessThan expectedSpecialisations;
    assert lib.hasSuffix "-Development" developmentConfig.system.nixos.label;
    assert lib.hasSuffix "-Design" designConfig.system.nixos.label;
    assert lib.hasSuffix "-SecurityAudit" securityAuditConfig.system.nixos.label;
    assert developmentHome.home.activationPackage.drvPath != null;
    assert designHome.home.activationPackage.drvPath != null;
    assert securityAuditHome.home.activationPackage.drvPath != null;
    assert hasAllPackages developmentHomePackages commonPackages
    && hasAllPackages designHomePackages commonPackages
    && hasAllPackages securityAuditHomePackages commonPackages
    || throw "${hostName} is missing packages from the evaluated Common set";
    assert hasAllPackages developmentHomePackages developmentOnlyPackages
    && hasAllPackages designHomePackages designOnlyPackages
    && hasAllPackages securityAuditHomePackages securityAuditOnlyPackages
    || throw "${hostName} is missing packages from its evaluated work-mode set";
    assert hasAllPackages securityAuditHomePackages additionalSecurityAuditPackages
    && hasNoPackages developmentHomePackages additionalSecurityAuditPackages
    && hasNoPackages designHomePackages additionalSecurityAuditPackages
    || throw "${hostName} local-analysis tools must be exclusive to SecurityAudit";
    assert hasLabConfig securityAuditHome
    && hasNoLabConfig developmentHome
    && hasNoLabConfig designHome
    || throw "${hostName} practice-lab Quadlets must be exclusive to SecurityAudit";
    assert hasRunpodSecret providerEnabledHome
    && hasSaladSecret providerEnabledHome
    && !(hasRunpodSecret developmentHome)
    && !(hasRunpodSecret designHome)
    && !(hasSaladSecret developmentHome)
    && !(hasSaladSecret designHome)
    && (
      if hostMetadata.${hostName}.features.gpuRemote or false
      then
        hasRunpodSecret securityAuditHome
        && hasSaladSecret securityAuditHome
      else
        !(hasRunpodSecret securityAuditHome)
        && !(hasSaladSecret securityAuditHome)
    )
    || throw "${hostName} provider API keys must be exclusive to SecurityAudit";
    assert hasC2Flag securityAuditHome
    && !(hasC2Flag developmentHome)
    && !(hasC2Flag designHome)
    && !providerEnabledHome.my.security.enableC2Frameworks
    || throw "${hostName} the disabled C2 flag must be exclusive to SecurityAudit";
    assert setsAreDisjoint developmentOnlyPackages designOnlyPackages
    && setsAreDisjoint developmentOnlyPackages securityAuditOnlyPackages
    && setsAreDisjoint designOnlyPackages securityAuditOnlyPackages
    || throw "${hostName} has overlapping Development, Design or SecurityAudit packages";
    assert setsAreDisjoint commonPackages developmentOnlyPackages
    && setsAreDisjoint commonPackages designOnlyPackages
    && setsAreDisjoint commonPackages securityAuditOnlyPackages
    || throw "${hostName} has a package shared by Common and a work mode";
    assert builtins.elem "podman-compose" developmentOnlyPackages
    && hasNoPackages designOnlyPackages ["podman-compose"]
    && hasNoPackages securityAuditOnlyPackages ["podman-compose"]
    || throw "${hostName} podman-compose must be exclusive to Development";
    assert (
      if hostMetadata.${hostName}.role == "desktop"
      then hasAllPackages developmentSystemPackages winAppsPackages
      else hasNoPackages developmentSystemPackages winAppsPackages
    )
    || throw "${hostName} has incorrect WinApps package scope";
    assert lib.sort builtins.lessThan developmentSystemPackages
    == lib.sort builtins.lessThan designSystemPackages;
    assert lib.sort builtins.lessThan developmentSystemPackages
    == lib.sort builtins.lessThan
    (packageNames securityAuditConfig.environment.systemPackages); true;

  roleBoundaryCheck = assert builtins.all
  (hostName:
    checkRoleBoundaries hostName nixosConfigurations.${hostName})
  (builtins.attrNames nixosConfigurations);
    pkgs.runCommand "work-mode-role-boundaries" {} ''
      touch "$out"
    '';

  # Toda cuenta normal recibe su hash por SOPS antes de crearse.
  checkUserAccounts = hostName: host: let
    inherit (host) config;
    failed = map (a: a.message) (builtins.filter (a: !a.assertion) config.assertions);
    normal = lib.filterAttrs (_: user: user.isNormalUser) config.users.users;
    fromSops = name: user: let
      secret = config.sops.secrets."users/${name}/password-hash";
    in
      secret.neededForUsers && user.hashedPasswordFile == secret.path;
    principal = builtins.head hostMetadata.${hostName}.users;
  in
    if failed != []
    then throw "${hostName}: ${lib.concatStringsSep "\n" failed}"
    else
      !config.users.mutableUsers
      && lib.all lib.id (lib.mapAttrsToList fromSops normal)
      && builtins.elem "wheel" normal.${principal}.extraGroups
      && config.security.sudo.wheelNeedsPassword;

  userAccountsCheck = assert lib.all lib.id (lib.mapAttrsToList checkUserAccounts nixosConfigurations);
    pkgs.runCommand "user-accounts" {} ''
      touch "$out"
    '';

  # Cada composición debe evaluar con cada rol que tenga algún host.
  hostPerRole = lib.listToAttrs (map (hostName:
      lib.nameValuePair hostMetadata.${hostName}.role hostName)
    (lib.reverseList (builtins.attrNames hostMetadata)));

  compositionCheck = desktop: let
    toplevel = hostName:
      builtins.unsafeDiscardStringContext
      ((mkHost hostName (hostMetadata.${hostName} // {inherit desktop;})).extendModules {
        # Los perfiles de trabajo ya los cubre role-boundaries.
        modules = [{specialisation = lib.mkForce {};}];
      }).config.system.build.toplevel.drvPath;
  in
    pkgs.runCommand "composition-${desktop}" {
      evaluated = map toplevel (builtins.attrValues hostPerRole);
    } ''
      touch "$out"
    '';

  compositionChecks = lib.listToAttrs (map (name:
      lib.nameValuePair "composition-${name}" (compositionCheck name))
    discover.compositions);

  gpuRemoteReadonlyCheck =
    pkgs.runCommand "gpu-remote-readonly-tests" {
      nativeBuildInputs = [pkgs.python3];
    } ''
      cp -r ${../modules/home/packages/security-audit/gpu-remote} gpu-remote
      chmod -R u+w gpu-remote
      cd gpu-remote
      python -m unittest discover -v
      touch "$out"
    '';
  repositoryQualityCheck =
    pkgs.runCommand "repository-quality" {
      nativeBuildInputs = [pkgs.alejandra pkgs.statix pkgs.deadnix pkgs.gitleaks];
      src = ../.;
    } ''
      mkdir source
      cp -R "$src"/. source/
      chmod -R u+w source
      cd source
      alejandra --check .
      statix check .
      deadnix --fail .
      gitleaks dir --redact --no-banner .
      touch "$out"
    '';

  # Every physical workstation is build-checked without activating it.
  hostToplevelChecks =
    lib.mapAttrs' (
      hostName: host:
        lib.nameValuePair "host-${hostName}" host.config.system.build.toplevel
    )
    nixosConfigurations;
in
  {
    # Host toplevels are built selectively by CI; checks validate contracts and modules.

    role-boundaries = roleBoundaryCheck;
    user-accounts = userAccountsCheck;
    gpu-remote-readonly = gpuRemoteReadonlyCheck;
    repository-quality = repositoryQualityCheck;
  }
  // compositionChecks
  // hostToplevelChecks
