{
  config,
  globals,
  lib,
  mylib,
  hostMeta,
  ...
}:
let
  cfg = config.modules.os.ssh-hosts;

  selfOnTailnet = hostMeta ? tailscale && hostMeta.tailscale ? ip;

  tailnetNodes = mylib.fleet.tailnetNodes;

  mux = {
    controlMaster = "auto";
    controlPath = "~/.ssh/control-%C";
    controlPersist = "10m";
  };

  mkHost =
    name: node:
    {
      hostname = node.ssh.host or (mylib.fleet.primaryHostForNode name node);
      user = node.ssh.user or globals.identity.user.username;
    }
    // lib.optionalAttrs (lib.attrByPath [ "ssh" "multiplex" ] false node) mux;
in
{
  options.modules.os.ssh-hosts = {
    enable = lib.mkEnableOption "SSH configuration module";

    github = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
      };
    };
  };

  config = lib.mkIf cfg.enable {
    programs.ssh = {
      enable = true;
      enableDefaultConfig = false;

      settings = {
        "*" = {
          addKeysToAgent = "yes";
          controlMaster = "no";
          controlPersist = "no";
          hashKnownHosts = true;
          serverAliveInterval = 15;
          serverAliveCountMax = 6;
          compression = true;
          forwardAgent = true;
          forwardX11 = false;
        };
      }
      // lib.optionalAttrs cfg.github.enable {
        "github.com" = {
          hostname = "ssh.github.com";
          user = "git";
          port = 443;
          identityFile = config.sops.secrets.SSH_GITHUB.path;
          identitiesOnly = true;
        };
      }
      // lib.optionalAttrs selfOnTailnet (
        lib.mapAttrs' (name: node: lib.nameValuePair name (mkHost name node)) tailnetNodes
      );
    };

    home.file.".ssh/config".force = true;
  };
}
