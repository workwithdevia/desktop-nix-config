{
  lib,
  crane,
  rustPlatform,
  rustToolchain,
  makeWrapper,
  matugen,
  wl-clipboard,
  freetype,
  fontconfig,
  libpulseaudio,
  libxkbcommon,
  libxcb,
  libx11,
  openssl,
  pkg-config,
  vulkan-loader,
  wayland,
  systemd,
  pipewire,
  src,
  cargoLock,
  version,
  profile ? "release",
}: let
  pname = "gpuishell";

  # Crane now selects its build stdenv through stdenvSelector. Keep the same
  # LLVM + mold linker choice as upstream without the deprecated `stdenv` arg.
  craneLib = (crane.overrideToolchain rustToolchain).overrideScope (_: _: {
    stdenvSelector = p: let
      base = p.llvmPackages.stdenv;
      addBinTools = old: {
        cc = old.cc.override {
          inherit (p.llvmPackages) bintools;
        };
      };
    in
      lib.pipe base [
        (stdenv: stdenv.override addBinTools)
        p.stdenvAdapters.useMoldLinker
      ];
  });

  commonArgs = rec {
    inherit pname version src cargoLock;

    nativeBuildInputs = [
      pkg-config
      rustPlatform.bindgenHook
      makeWrapper
      matugen
    ];

    buildInputs = [
      openssl
      fontconfig
      libxkbcommon
      libxcb
      libx11
      wayland
      vulkan-loader
      freetype
      libpulseaudio
      pipewire
      systemd
    ];

    env = {
      CARGO_PROFILE = profile;
      TARGET_DIR =
        "target/"
        + (
          if profile == "dev"
          then "debug"
          else profile
        );
      NIX_LDFLAGS = "-rpath ${
        lib.makeLibraryPath [
          vulkan-loader
          wayland
        ]
      }";
    };

    dontPatchELF = true;
    doCheck = false;

    cargoVendorDir = craneLib.vendorCargoDeps {
      inherit src cargoLock;

      # Keep the upstream bindgen workaround: the vendored crate tree is
      # read-only, so clang's macro fallback scratch files belong in OUT_DIR.
      overrideVendorCargoPackage = p: drv:
        if p.name == "libspa-sys" || p.name == "pipewire-sys"
        then
          drv.overrideAttrs (_: {
            postPatch = ''
              substituteInPlace build.rs \
                --replace-fail '.clang_macro_fallback()' \
                  '.clang_macro_fallback().clang_macro_fallback_build_dir(env::var("OUT_DIR").unwrap())'
            '';
          })
        else drv;
    };
  };

  cargoArtifacts = craneLib.buildDepsOnly commonArgs;
in
  craneLib.buildPackage (
    lib.recursiveUpdate commonArgs {
      inherit cargoArtifacts;

      postInstall = ''
        wrapProgram $out/bin/${pname} \
          --prefix PATH : ${lib.makeBinPath [matugen wl-clipboard]}
      '';

      meta = {
        mainProgram = pname;
        description = "A Wayland desktop shell built with GPUI";
        homepage = "https://github.com/andre-brandao/gpui-shell";
        license = lib.licenses.mit;
        platforms = lib.platforms.linux;
      };
    }
  )
