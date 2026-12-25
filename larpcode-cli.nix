{
  lib,
  stdenvNoCC,
  fetchurl,
  patchelf,
  glibc,
  zlib,
  release,
}:
let
  inherit (stdenvNoCC.hostPlatform) system;
  inherit (release) version;

  asset =
    release.assets.cli.${system}
      or (throw "larpcode-cli: no prebuilt binary for ${system} is listed in release.json");

  # Optional helpers, bundled the same way as packaging/arch/PKGBUILD. They
  # keep the Tor and curl-impersonate features working offline on NixOS.
  helpers = {
    x86_64-linux = {
      tor = {
        url = "https://archive.torproject.org/tor-package-archive/torbrowser/16.0.3/tor-expert-bundle-linux-x86_64-16.0.3.tar.gz";
        hash = "sha256-o/rg08JjuBugnjRGvSr5K8n49u31vY8Wq2ZsYUDcKfc=";
      };
      curl = {
        url = "https://github.com/lexiforest/curl-impersonate/releases/download/v2.3.2/curl-impersonate-v2.3.2.x86_64-linux-gnu.tar.gz";
        hash = "sha256-vJvSUi/hhQ3VTA//GJyN1gbfPyIqsqkF8t0lUSPD9JU=";
      };
    };
    aarch64-linux = {
      tor = {
        url = "https://archive.torproject.org/tor-package-archive/torbrowser/16.0.3/tor-expert-bundle-linux-aarch64-16.0.3.tar.gz";
        hash = "sha256-QlKpY1+nyatluyZWg2T3atrwt/I6HmBEjC2FWv3T9Xs=";
      };
      curl = {
        url = "https://github.com/lexiforest/curl-impersonate/releases/download/v2.3.2/curl-impersonate-v2.3.2.aarch64-linux-gnu.tar.gz";
        hash = "sha256-NaNR24g/XOgpRb2CgMcnsI4nqkhZTU654JHYyA6TbVI=";
      };
    };
  };
  helperSet = helpers.${system} or (throw "larpcode-cli: no bundled helpers for ${system}");
  torSrc = fetchurl { inherit (helperSet.tor) url hash; };
  curlSrc = fetchurl { inherit (helperSet.curl) url hash; };

  interpreter =
    if system == "aarch64-linux" then
      "${glibc}/lib/ld-linux-aarch64.so.1"
    else
      "${glibc}/lib/ld-linux-x86-64.so.2";

  meta = {
    description = "LarpCode terminal user interface (AI coding agent)";
    homepage = "https://github.com/Tazmyan/LarpCode";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "larpcode";
  };
in
if asset.hash == null || asset.hash == "" then
  stdenvNoCC.mkDerivation {
    pname = "larpcode-cli";
    inherit version meta;
    dontUnpack = true;
    buildCommand = ''
      echo "larpcode-cli: release.json has no hash for ${system} in v${version}." >&2
      exit 1
    '';
  }
else
  let
    src = fetchurl { inherit (asset) url hash; };
  in
  stdenvNoCC.mkDerivation {
    pname = "larpcode-cli";
    inherit version meta src;
    dontUnpack = true;
    dontStrip = true;
    dontConfigure = true;
    dontBuild = true;
    nativeBuildInputs = [ patchelf ];

    installPhase = ''
      runHook preInstall

      mkdir -p $out/bin $out/libexec/larpcode/deps/tor $out/libexec/larpcode/deps/impersonate
      install -m755 ${src} $out/libexec/larpcode/larpcode

      mkdir -p tor-bundle curl-bundle
      tar -xzf ${torSrc} -C tor-bundle
      tar -xzf ${curlSrc} -C curl-bundle

      install -m755 tor-bundle/tor/tor $out/libexec/larpcode/deps/tor/tor
      for lib in tor-bundle/tor/lib*.so*; do
        install -m644 "$lib" $out/libexec/larpcode/deps/tor/
      done
      cp -r tor-bundle/tor/pluggable_transports $out/libexec/larpcode/deps/tor/pluggable_transports
      install -m644 tor-bundle/data/geoip tor-bundle/data/geoip6 $out/libexec/larpcode/deps/tor/
      install -m755 curl-bundle/curl-impersonate $out/libexec/larpcode/deps/impersonate/curl-impersonate

      # Third-party licenses shipped by the helper bundles.
      mkdir -p $out/share/doc/larpcode/tor $out/share/doc/larpcode/curl-impersonate
      install -m644 tor-bundle/docs/*.txt $out/share/doc/larpcode/tor/
      install -m644 curl-bundle/LICENSE* $out/share/doc/larpcode/curl-impersonate/

      # Point the prebuilt ELF files at the NixOS glibc and the bundled libraries.
      patchelf --set-interpreter ${interpreter} --set-rpath "${glibc}/lib" $out/libexec/larpcode/larpcode
      patchelf --set-interpreter ${interpreter} --set-rpath '$ORIGIN' $out/libexec/larpcode/deps/tor/tor
      install -m755 ${zlib}/lib/libz.so.1 $out/libexec/larpcode/deps/tor/libz.so.1
      for lib in $out/libexec/larpcode/deps/tor/lib*.so*; do
        patchelf --set-rpath '$ORIGIN' "$lib"
      done
      patchelf --set-interpreter ${interpreter} $out/libexec/larpcode/deps/impersonate/curl-impersonate

      # A symlink would make the CLI resolve process.execPath to $out/bin, so
      # use a small wrapper that starts the real binary next to its deps/ dir.
      cat > $out/bin/larpcode <<EOF
      #!${stdenvNoCC.shell}
      # Nix installs are read-only: update through the flake, not the built-in updater.
      export OPENCODE_DISABLE_AUTOUPDATE=\''${OPENCODE_DISABLE_AUTOUPDATE:-1}
      exec $out/libexec/larpcode/larpcode "\$@"
      EOF
      chmod 755 $out/bin/larpcode

      runHook postInstall
    '';
  }
