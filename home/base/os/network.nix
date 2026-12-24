{
  lib,
  pkgs,
  config,
  ...
}:
let
  cfg = config.modules.os.network.tools;
in
{
  config = lib.mkIf cfg.enable {

    home.packages = lib.optionals pkgs.stdenv.hostPlatform.isLinux (
      with pkgs;
      [

        iputils

        nftables

        nexttrace

        tshark

        ngrep
      ]
    );
  };
}
