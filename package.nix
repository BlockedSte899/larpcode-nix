{ lib, stdenv, bun, nodejs, zstd, writableTmpDirAsHomeHook
, makeBinaryWrapper, ripgrep, wayland, libxcb, src }:

let
  version = "1.0.2-unstable-2026-11-20";
  bunDeps = stdenv.mkDerivation {
    pname = "larpcode-bun-deps";
    inherit version src;
    nativeBuildInputs = [ bun zstd writableTmpDirAsHomeHook ];
    impureEnvVars = lib.fetchers.proxyImpureEnvVars;
    dontConfigure = true;
    buildPhase = ''
      runHook preBuild
      export BUN_INSTALL_CACHE_DIR="$(mktemp -d)"
      bun pm fetch --os='*' --cpu='*' --libc='*'
      find "$BUN_INSTALL_CACHE_DIR" -mindepth 2 -maxdepth 3 -type l -delete
      find "$BUN_INSTALL_CACHE_DIR" -mindepth 1 -maxdepth 2 -type d -empty -delete
      mkdir -p "$out"
      LC_ALL=C tar --sort=name --mtime="@$SOURCE_DATE_EPOCH" \
        --owner=0 --group=0 --numeric-owner \
        --pax-option=exthdr.name=%d/PaxHeaders/%f,delete=atime,delete=ctime \
        --zstd -cf "$out/bun-cache.tar.zst" -C "$BUN_INSTALL_CACHE_DIR" .
      runHook postBuild
    '';
    outputHash = "sha256-cVY4fyNlxizOeZOs/7M9VrbaL7YPv8Rj4tto+Ch9G6Q=";
    outputHashMode = "recursive";
  };
in
stdenv.mkDerivation {
  pname = "larpcode";
  inherit version src;
  nativeBuildInputs = [ bun nodejs zstd writableTmpDirAsHomeHook makeBinaryWrapper ];
  env = {
    OPENCODE_VERSION = version;
    OPENCODE_CHANNEL = "latest";
    OPENCODE_DISABLE_MODELS_FETCH = "1";
    NODE_OPTIONS = "--max-old-space-size=4096";
  };
  configurePhase = ''
    runHook preConfigure
    export BUN_INSTALL_CACHE_DIR="$(mktemp -d)"
    tar --zstd --no-same-owner -xf "${bunDeps}/bun-cache.tar.zst" -C "$BUN_INSTALL_CACHE_DIR"
    bun install --offline --frozen-lockfile --ignore-scripts
    patchShebangs node_modules packages/*/node_modules
    runHook postConfigure
  '';
  buildPhase = ''
    runHook preBuild
    cd packages/cli
    bun --bun ./script/build.ts --single --skip-install --skip-web-ui
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    install -Dm755 dist/cli-*/bin/opencode "$out/bin/larpcode"
    wrapProgram "$out/bin/larpcode" \
      --set OPENCODE_DISABLE_AUTOUPDATE true \
      --suffix PATH : ${lib.makeBinPath [ ripgrep ]} \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ stdenv.cc.cc wayland libxcb ]}
    runHook postInstall
  '';
  dontStrip = true;
  meta = {
    description = "Unofficial Linux build of the LarpCode CLI";
    homepage = "https://github.com/Tazmyan/LarpCode";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    mainProgram = "larpcode";
  };
}
