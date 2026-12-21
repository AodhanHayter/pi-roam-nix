{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.pi-roam;
in
{
  options.services.pi-roam = {
    enable = lib.mkEnableOption "the Pi Roam server as a systemd user service";
    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ./package.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ./package.nix { }";
      description = "The Pi Roam package to run and add to the user profile.";
    };
    port = lib.mkOption {
      type = lib.types.port;
      default = 8799;
      description = "Local HTTP port for the default Pi.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [ (lib.hm.assertions.assertPlatform "services.pi-roam" pkgs lib.platforms.linux) ];
    home.packages = [ cfg.package ];
    systemd.user.services.pi-roam = {
      Unit.Description = "Pi Roam server";
      Service = {
        ExecStart = "${lib.getExe cfg.package} server --port ${toString cfg.port}";
        Restart = "on-failure";
        RestartSec = 5;
      };
      Install.WantedBy = [ "default.target" ];
    };
  };
}
