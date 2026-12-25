{ self }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.larpcode;
  system = pkgs.stdenv.hostPlatform.system;

  cliDefault = self.packages.${system}.larpcode-cli;
  desktopDefault = self.packages.${system}.larpcode-desktop;
in
{
  options.programs.larpcode = {
    enable = lib.mkEnableOption "LarpCode CLI, the terminal user interface (TUI)";

    package = lib.mkOption {
      type = lib.types.package;
      default = cliDefault;
      defaultText = lib.literalExpression "larpcode.packages.${pkgs.stdenv.hostPlatform.system}.larpcode-cli";
      description = "The LarpCode CLI (TUI) package to install.";
    };

    desktop = {
      enable = lib.mkEnableOption "LarpCode desktop app, the graphical interface (GUI)";

      package = lib.mkOption {
        type = lib.types.package;
        default = desktopDefault;
        defaultText = lib.literalExpression "larpcode.packages.${pkgs.stdenv.hostPlatform.system}.larpcode-desktop";
        description = ''
          The LarpCode desktop package to install. The default wraps the
          AppImage published in the larpcode-nix GitHub release.
        '';
      };
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      home.packages = [ cfg.package ];
    })
    (lib.mkIf cfg.desktop.enable {
      home.packages = [ cfg.desktop.package ];
    })
  ];
}
