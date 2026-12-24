{
  pkgs,
  globals,
  lib,
  config,
  ...
}:
let
  cfg = config.modules.desktop.vm;
in
{
  options.modules.desktop.vm.enable = lib.mkEnableOption "desktop NixOS container (nixos-minimal)";

  config.containers = lib.mkIf cfg.enable {
    nixos-minimal = {
      autoStart = false;
      ephemeral = false;
      privateNetwork = true;
      hostAddress = "10.254.0.1";
      localAddress = "10.254.0.2";
      specialArgs = {
        inherit globals;
      };
      config = {
        imports = [
          (pkgs.path + "/nixos/modules/profiles/minimal.nix")
        ];

        networking.hostName = "nixos-minimal";
        networking.firewall.allowedTCPPorts = [ 22 ];

        services.openssh = {
          enable = true;
          settings = {
            PermitRootLogin = "prohibit-password";
            PasswordAuthentication = false;
          };
        };

        users.users.root.openssh.authorizedKeys.keys = globals.auth.adminKeys;

        system.stateVersion = "24.11";
      };
    };
  };
}
