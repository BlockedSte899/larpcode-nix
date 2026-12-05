{
  description = "Unofficial LarpCode CLI package for Linux";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    larpcode = {
      url = "github:Tazmyan/LarpCode/816bd24a287ebd7dc55fd7fceaaac622822a4705";
      flake = false;
    };
  };

  outputs = { nixpkgs, larpcode, ... }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in {
      packages = forAllSystems (system:
        let
          pkgs = import nixpkgs { inherit system; };
          package = pkgs.callPackage ./package.nix { src = larpcode; };
          routed = pkgs.runCommand "larpcode-routed-${package.version}" {
            nativeBuildInputs = [ pkgs.makeWrapper ];
            meta = package.meta // {
              description = "LarpCode CLI with Tor and curl-impersonate configured";
            };
          } ''
            mkdir -p "$out/bin"
            makeWrapper ${package}/bin/larpcode "$out/bin/larpcode" \
              --set-default LARPCODE_TOR_BIN ${pkgs.tor}/bin/tor \
              --set-default LARPCODE_CURL_IMPERSONATE ${pkgs.curl-impersonate}/bin/curl-impersonate \
              --set-default LARPCODE_EGRESS tor
          '';
        in {
          default = package;
          larpcode = package;
          larpcode-routed = routed;
        });
      nixosModules.warp = { ... }: {
        services.cloudflare-warp.enable = true;
      };
    };
}
