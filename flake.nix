{
  description = "LarpCode (TUI + desktop GUI) packages and Home Manager module for NixOS";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { self, nixpkgs, home-manager }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      inherit (nixpkgs) lib;
      release = builtins.fromJSON (builtins.readFile ./release.json);

      forAllSystems =
        f:
        lib.genAttrs systems (
          system:
          f {
            pkgs = nixpkgs.legacyPackages.${system};
            inherit system;
          }
        );

      hmModule = import ./hm-module.nix { inherit self; };

      homeConfiguration =
        { pkgs, extraModules }:
        (home-manager.lib.homeManagerConfiguration {
          inherit pkgs;
          modules = [
            hmModule
            {
              home.username = "larpcode";
              home.homeDirectory = "/home/larpcode";
              home.stateVersion = "26.11";
            }
          ] ++ extraModules;
        }).config;
    in
    {
      packages = forAllSystems ({ pkgs, ... }: {
        larpcode-cli = pkgs.callPackage ./larpcode-cli.nix { inherit release; };
        larpcode-desktop = pkgs.callPackage ./larpcode-desktop.nix { inherit release; };
        default = self.packages.${pkgs.stdenv.hostPlatform.system}.larpcode-cli;
      });

      apps = forAllSystems ({ pkgs, system }: {
        larpcode-cli = {
          type = "app";
          program = "${self.packages.${system}.larpcode-cli}/bin/larpcode";
          meta.description = "Run the LarpCode terminal UI (TUI)";
        };
        larpcode-desktop = {
          type = "app";
          program = "${self.packages.${system}.larpcode-desktop}/bin/larpcode-desktop";
          meta.description = "Run the LarpCode desktop app (GUI)";
        };
        default = self.apps.${system}.larpcode-cli;
      });

      homeManagerModules = {
        default = hmModule;
        larpcode = hmModule;
      };

      checks = forAllSystems ({ pkgs, system }: {
        cli-smoke = pkgs.runCommand "larpcode-cli-smoke" {
          nativeBuildInputs = [ self.packages.${system}.larpcode-cli ];
        } ''
          export HOME="$TMPDIR"
          test "$(larpcode --version)" = "larpcode v${release.version}"
          larpcode --help > /dev/null
          store="$(dirname "$(dirname "$(readlink -f "$(command -v larpcode)")")")"
          # The bundled helpers must start with the patched NixOS glibc.
          "$store/libexec/larpcode/deps/tor/tor" --version > /dev/null
          "$store/libexec/larpcode/deps/impersonate/curl-impersonate" --version > /dev/null
          touch $out
        '';

        hm-module =
          let
            home = homeConfiguration {
              inherit pkgs;
              extraModules = [
                {
                  programs.larpcode.enable = true;
                }
              ];
            };
            names = map (p: p.pname or p.name or "") home.home.packages;
          in
          pkgs.runCommand "larpcode-hm-module-check" { } (
            if lib.elem "larpcode-cli" names then
              "touch $out"
            else
              ''
                echo "programs.larpcode.enable did not add larpcode-cli to home.packages: ${lib.concatStringsSep ", " names}" >&2
                exit 1
              ''
          );

        hm-module-desktop =
          let
            home = homeConfiguration {
              inherit pkgs;
              extraModules = [
                {
                  programs.larpcode.enable = true;
                  programs.larpcode.desktop.enable = true;
                  programs.larpcode.package = pkgs.hello;
                  programs.larpcode.desktop.package = pkgs.hello;
                }
              ];
            };
            count = lib.count (p: (p.pname or p.name or "") == "hello") home.home.packages;
          in
          pkgs.runCommand "larpcode-hm-module-desktop-check" { } (
            if count >= 2 then
              "touch $out"
            else
              ''
                echo "desktop options did not add both configured packages to home.packages (found ${toString count})" >&2
                exit 1
              ''
          );

        cli-nixos = pkgs.testers.runNixOSTest {
          name = "larpcode-cli";
          nodes.machine = {
            environment.systemPackages = [ self.packages.${system}.larpcode-cli ];
          };
          testScript = ''
            machine.wait_for_unit("multi-user.target")
            version = machine.succeed("larpcode --version").strip()
            assert version == "larpcode v${release.version}", version
            machine.succeed("larpcode --help > /dev/null")
            # The bundled helpers must start on NixOS too.
            store = machine.succeed("dirname $(dirname $(readlink -f $(which larpcode)))").strip()
            machine.succeed(f"{store}/libexec/larpcode/deps/tor/tor --version > /dev/null")
            machine.succeed(f"{store}/libexec/larpcode/deps/impersonate/curl-impersonate --version > /dev/null")
          '';
        };
      });
    };
}
