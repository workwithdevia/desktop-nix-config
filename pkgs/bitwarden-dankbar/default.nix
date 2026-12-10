{
  bitwardenSrc,
  rustPlatform,
  runCommand,
  bash,
  coreutils,
  findutils,
}: let
  version = "1.12.9-dms.2";

  # Each helper is its own Rust crate with a checked-in Cargo.lock.
  # buildRustPackage vendors its dependencies through Nix; Cargo never builds
  # from a mutable checkout or downloads crates during the system activation.
  mkHelper = crate: binary: let
    crateSrc = bitwardenSrc + "/${crate}";
  in
    rustPlatform.buildRustPackage {
      pname = binary;
      inherit version;
      src = crateSrc;
      cargoLock.lockFile = crateSrc + "/Cargo.lock";
      cargoBuildFlags = ["--bin" binary];
      doCheck = false;

      # Run the upstream self-test against the exact binary that will be
      # embedded into the immutable plugin source tree.
      postInstall = ''
        "$out/bin/${binary}" --self-test
      '';
    };

  vaultHelper = mkHelper "vault" "qs-bitwarden-vault";
  unlockKeyHelper = mkHelper "unlock-key" "qs-bitwarden-unlock-key";
  sshAgentHelper = mkHelper "agent" "qs-bitwarden-ssh-agent";
in
  runCommand "dms-bitwarden-dankbar-${version}" {
    nativeBuildInputs = [bash coreutils findutils];
  } ''
    set -euo pipefail

    # Keep the complete upstream plugin layout because the QML code resolves
    # helpers relative to its own plugin directory.
    mkdir -p "$out"
    cp -a "${bitwardenSrc}/." "$out/"
    chmod -R u+w "$out"

    # The plugin's supported local-build paths. These are deliberately under
    # target/debug: the upstream DMS port refuses to launch unverified bundled
    # artifacts and checks the adjacent .source-sha256 file before execution.
    install -D -m 0555 \
      "${vaultHelper}/bin/qs-bitwarden-vault" \
      "$out/vault/target/debug/qs-bitwarden-vault"
    install -D -m 0555 \
      "${unlockKeyHelper}/bin/qs-bitwarden-unlock-key" \
      "$out/unlock-key/target/debug/qs-bitwarden-unlock-key"
    install -D -m 0555 \
      "${sshAgentHelper}/bin/qs-bitwarden-ssh-agent" \
      "$out/agent/target/debug/qs-bitwarden-ssh-agent"

    # Generate the provenance stamps exactly as the upstream build script does.
    bash "$out/scripts/helper-source-hash.sh" "$out/vault" \
      > "$out/vault/target/debug/qs-bitwarden-vault.source-sha256"
    bash "$out/scripts/helper-source-hash.sh" "$out/unlock-key" \
      > "$out/unlock-key/target/debug/qs-bitwarden-unlock-key.source-sha256"
    bash "$out/scripts/helper-source-hash.sh" "$out/agent" \
      > "$out/agent/target/debug/qs-bitwarden-ssh-agent.source-sha256"

    chmod -R a-w "$out"
  ''
