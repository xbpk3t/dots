{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.os.rex-server;
in
{
  imports = [ inputs.rex.homeManagerModules.default ];

  options.modules.os.rex-server = {
    enable = lib.mkEnableOption "rex (terminal multiplexer; Linux 上装 CLI + personal server，macOS 只写配置)";
  };

  config = lib.mkIf cfg.enable {
    programs.rex = {
      enable = true;
      config = ./rex/init.lua;
    }
    // lib.optionalAttrs (!pkgs.stdenv.hostPlatform.isLinux) { package = null; };

    services.rex.enable = pkgs.stdenv.hostPlatform.isLinux;
  };
}
