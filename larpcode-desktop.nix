{
  lib,
  stdenvNoCC,
  fetchurl,
  appimageTools,
  release,
}:
let
  inherit (stdenvNoCC.hostPlatform) system;
  inherit (release) version;

  asset = release.assets.desktop.${system} or null;
  available = asset != null && asset.hash != null && asset.hash != "";

  meta = {
    description = "LarpCode desktop app (Electron GUI, wrapped AppImage)";
    homepage = "https://github.com/Tazmyan/LarpCode";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "larpcode-desktop";
  };
in
if !available then
  stdenvNoCC.mkDerivation {
    pname = "larpcode-desktop";
    inherit version meta;
    dontUnpack = true;
    buildCommand = ''
      echo "larpcode-desktop: no Linux AppImage for ${system} in v${version} (release.json)." >&2
      echo "Run the 'nix' GitHub workflow to build the AppImage (repository Actions -> nix -> Run workflow) and update release.json." >&2
      exit 1
    '';
  }
else
  let
    src = fetchurl { inherit (asset) url hash; };

    appimageContents = appimageTools.extract {
      pname = "larpcode-desktop";
      inherit version src;
    };
  in
  appimageTools.wrapAppImage {
    pname = "larpcode-desktop";
    inherit version meta;
    contents = appimageContents;

    # Runs inside the FHS environment that wraps the AppImage. Installs the
    # freedesktop entry and icons so the app shows up in menus.
    extraInstallCommands = ''
      mkdir -p $out/share/applications

      desktopFile="$(find ${appimageContents} -maxdepth 3 -name '*.desktop' | head -n 1)"
      if [ -z "$desktopFile" ]; then
        echo "larpcode-desktop: no .desktop file found in the AppImage" >&2
        exit 1
      fi
      install -m644 "$desktopFile" $out/share/applications/ai.larpcode.desktop.desktop
      sed -i -E 's|^Exec=.*|Exec=larpcode-desktop %U|; /^TryExec=/d' $out/share/applications/ai.larpcode.desktop.desktop

      if [ -d ${appimageContents}/usr/share/icons ]; then
        cp -r --no-preserve=mode ${appimageContents}/usr/share/icons $out/share/
      fi
      for icon in ${appimageContents}/*.png; do
        if [ -f "$icon" ]; then
          install -Dm644 "$icon" $out/share/icons/hicolor/512x512/apps/ai.larpcode.desktop.png
        fi
      done
    '';
  }
