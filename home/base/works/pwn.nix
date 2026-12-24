{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.works.pwn.penetration;
in
{
  config = lib.mkIf cfg.enable {

    home.packages = lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.snort ];
  };
}
