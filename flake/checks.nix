{
  pkgs,
  lib,
  nixosConfigurations,
  username,
  homeManager,
  sopsModule,
}: let
  homeUser = config: role: let
    roleConfig =
      if role == "Development"
      then config.config
      else config.config.specialisation.${role}.configuration;
  in
    roleConfig.home-manager.users.${username};

  packageNames = packages: lib.unique (map lib.getName packages);
  evaluateHome = modules:
    homeManager.lib.homeManagerConfiguration {
      inherit pkgs;
      extraSpecialArgs.hostname = "pc-wwd";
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
              defaultSopsFile = ../hosts/pc-wwd/secrets.yaml;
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
    (import ../modules/profiles/work-profile-packages.nix);

  checkRoleBoundaries = hostName: host: let
    developmentConfig = host.config;
    designConfig = host.config.specialisation.Design.configuration;
    securityAuditConfig = host.config.specialisation.SecurityAudit.configuration;
    developmentHomePackages = packageNames (homeUser host "Development").home.packages;
    designHomePackages = packageNames (homeUser host "Design").home.packages;
    securityAuditHomePackages = packageNames (homeUser host "SecurityAudit").home.packages;
    developmentSystemPackages = packageNames developmentConfig.environment.systemPackages;
    designSystemPackages = packageNames designConfig.environment.systemPackages;
    developmentOnlyPackages = modePackages.Development;
    designOnlyPackages = modePackages.Design;
    securityAuditOnlyPackages = modePackages.SecurityAudit;
    setsAreDisjoint = left: right: lib.intersectLists left right == [];
    hasAllPackages = available: required:
      builtins.all (package: builtins.elem package available) required;
    hasNoPackages = available: forbidden:
      builtins.all (package: !(builtins.elem package available)) forbidden;
    winAppsPackages = ["winapps" "winapps-launcher"];
    gpuRemotePackage = pkgs.callPackage ../modules/home/packages/security-audit/gpu-remote/package.nix {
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
      builtins.all (file: builtins.hasAttr file home.xdg.configFile) labConfigFiles;
    hasNoLabConfig = home: !(hasLabConfig home);
    hasRunpodSecret = home: builtins.hasAttr "runpod-api-key" home.sops.secrets;
    hasSaladSecret = home: builtins.hasAttr "salad-api-key" home.sops.secrets;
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
    assert lib.sort builtins.lessThan (builtins.attrNames host.config.specialisation) == ["Design" "SecurityAudit"];
    assert lib.hasSuffix "-Development" developmentConfig.system.nixos.label;
    assert lib.hasSuffix "-Design" designConfig.system.nixos.label;
    assert lib.hasSuffix "-SecurityAudit" securityAuditConfig.system.nixos.label;
    assert (homeUser host "Development").home.activationPackage.drvPath != null;
    assert (homeUser host "Design").home.activationPackage.drvPath != null;
    assert (homeUser host "SecurityAudit").home.activationPackage.drvPath != null;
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
    assert hasLabConfig (homeUser host "SecurityAudit")
    && hasNoLabConfig (homeUser host "Development")
    && hasNoLabConfig (homeUser host "Design")
    || throw "${hostName} practice-lab Quadlets must be exclusive to SecurityAudit";
    assert hasRunpodSecret providerEnabledHome
    && hasSaladSecret providerEnabledHome
    && !(hasRunpodSecret (homeUser host "Development"))
    && !(hasRunpodSecret (homeUser host "Design"))
    && !(hasSaladSecret (homeUser host "Development"))
    && !(hasSaladSecret (homeUser host "Design"))
    && (
      if hostName == "pc-wwd"
      then
        hasRunpodSecret (homeUser host "SecurityAudit")
        && hasSaladSecret (homeUser host "SecurityAudit")
      else
        !(hasRunpodSecret (homeUser host "SecurityAudit"))
        && !(hasSaladSecret (homeUser host "SecurityAudit"))
    )
    || throw "${hostName} provider API keys must be exclusive to SecurityAudit";
    assert hasC2Flag (homeUser host "SecurityAudit")
    && !(hasC2Flag (homeUser host "Development"))
    && !(hasC2Flag (homeUser host "Design"))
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
      if hostName == "pc-wwd"
      then hasAllPackages developmentSystemPackages winAppsPackages
      else hasNoPackages developmentSystemPackages winAppsPackages
    )
    || throw "${hostName} has incorrect WinApps package scope";
    assert lib.sort builtins.lessThan developmentSystemPackages == lib.sort builtins.lessThan designSystemPackages;
    assert lib.sort builtins.lessThan developmentSystemPackages == lib.sort builtins.lessThan (packageNames securityAuditConfig.environment.systemPackages); true;

  roleBoundaryCheck = assert builtins.all (hostName: checkRoleBoundaries hostName nixosConfigurations.${hostName}) ["pc-wwd" "pc-portatil"];
    pkgs.runCommand "work-mode-role-boundaries" {} "touch $out";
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
in
  builtins.mapAttrs (_: config: config.config.system.build.toplevel) nixosConfigurations
  // {
    role-boundaries = roleBoundaryCheck;
    gpu-remote-readonly = gpuRemoteReadonlyCheck;
  }
