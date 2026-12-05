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
        in {
          default = package;
          larpcode = package;
        });
    };
}
