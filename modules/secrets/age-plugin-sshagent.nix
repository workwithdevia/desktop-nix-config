{
  age,
  buildGoModule,
  fetchFromGitHub,
  lib,
}:
buildGoModule (finalAttrs: {
  pname = "age-plugin-sshagent";
  version = "0.1.1";

  src = fetchFromGitHub {
    owner = "eszio";
    repo = "age-plugin-sshagent";
    tag = "v${finalAttrs.version}";
    hash = "sha256-ogXZ+3bTGE3n+qfo8WeotjT35m2fcGfCcrooAjqzyyU=";
  };

  vendorHash = "sha256-bYx2qwP9FOZFP3a/NldnyU1FcBjdXusNkjvZdyPI1VI=";

  nativeCheckInputs = [age];

  meta = {
    description = "Derive age identities using an Ed25519 key held by an SSH agent";
    homepage = "https://github.com/eszio/age-plugin-sshagent";
    license = lib.licenses.bsd3;
    mainProgram = "age-plugin-sshagent";
  };
})
