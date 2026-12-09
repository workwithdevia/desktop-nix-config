# managed-by: desktop-nix-config-gentle-stack
{
  lib,
  stdenvNoCC,
  fetchurl,
  gnutar,
  gnugrep,
}: let
  version = "3.7.2";
  hostSystem = stdenvNoCC.hostPlatform.system;
  releaseArch =
    if hostSystem == "x86_64-linux"
    then "amd64"
    else if hostSystem == "aarch64-linux"
    then "arm64"
    else throw "Engram ${version} supports x86_64-linux and aarch64-linux, not ${hostSystem}";
  archiveName = "engram_${version}_linux_${releaseArch}.tar.gz";
  archiveHash =
    if releaseArch == "amd64"
    then "sha256-jbnV2xwVdLi4MKrE/76GwCQBSu1rmj8EBqwzYaFSzfA="
    else "sha256-zbvLaNPoQtPlLiftzO9V5v6YzjzbyQzXmJQyOwKe+1A=";
in
  stdenvNoCC.mkDerivation {
    pname = "engram";
    inherit version;

    src = fetchurl {
      name = archiveName;
      url = "https://github.com/Gentleman-Programming/engram/releases/download/v${version}/${archiveName}";
      hash = archiveHash;
    };

    nativeBuildInputs = [gnutar];
    dontUnpack = true;

    installPhase = ''
      runHook preInstall
      unpackDir="$TMPDIR/engram-unpack"
      mkdir -p "$out/bin" "$unpackDir"
      tar --extract --gzip --file "$src" --directory "$unpackDir"
      binary="$(find "$unpackDir" -type f -name engram -perm -0100 -print -quit)"
      if [ -z "$binary" ]; then
        echo "Engram archive did not contain an executable named engram" >&2
        exit 1
      fi
      install -m 0755 "$binary" "$out/bin/engram"
      runHook postInstall
    '';

    doInstallCheck = true;
    nativeInstallCheckInputs = [gnugrep];
    installCheckPhase = ''
      versionOutput="$($out/bin/engram version)"
      printf '%s\n' "$versionOutput"
      grep -Eq '(^|[^0-9])3[.]7[.]2([^0-9]|$)' <<< "$versionOutput"
    '';

    meta = {
      description = "Engram persistent memory core for AI coding agents";
      homepage = "https://github.com/Gentleman-Programming/engram";
      license = lib.licenses.mit;
      platforms = ["x86_64-linux" "aarch64-linux"];
      mainProgram = "engram";
    };
  }
