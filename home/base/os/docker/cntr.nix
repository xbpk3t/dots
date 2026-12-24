{
  config,
  lib,
  mylib,
  ...
}:
let
  cfg = config.modules.os.cntr;
in
{
  imports = [ ./auth.nix ];

  options.modules.os.cntr.enable = lib.mkEnableOption "cntr compose workflow env/files";

  config = lib.mkIf cfg.enable {
    modules.os.docker-auth.enable = true;

    sops.templates."cntr.env" = {
      content = ''
        DEFAULT_SK=${config.sops.placeholder.ME_SK}
        GITHUB_TOKEN=${config.sops.placeholder.GITHUB_TOKEN}
        RESEND_TOKEN=${config.sops.placeholder.RESEND_TOKEN}
        EDGE_NETWORK_EXTERNAL=true
      '';
    };

    home = {
      file.".cntr" = {
        source = mylib.relativeToRoot "home/base/os/docker/cntr";
        recursive = true;
        force = true;
      };

      file.".config/cntr/env" = {
        force = true;
        source = config.lib.file.mkOutOfStoreSymlink config.sops.templates."cntr.env".path;
      };

      sessionVariables = {
        DEFAULT_PASS = "$(cat ${config.sops.secrets.ME_PASS.path})";
        DEFAULT_PWGEN = "$(cat ${config.sops.secrets.ME_PWGEN.path})";
        DEFAULT_SK = "$(cat ${config.sops.secrets.ME_SK.path})";

        TAILSCALE_IPV4 = "$(tailscale ip -4 | head -n 1)";

        ACTIONS_RUNNER_TOKEN = "$(cat ${config.sops.secrets.GITHUB_TOKEN.path})";

        DOCKER_HUB_TOKEN = "$(cat ${config.sops.secrets.DOCKER_HUB_TOKEN.path})";
      };
    };
  };
}
