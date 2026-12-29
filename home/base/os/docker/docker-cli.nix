{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.os.container.enable;
in
{
  config = lib.mkIf cfg {
    programs.docker-cli = {
      enable = true;

      settings = {
        features = {
          # 注意应该是字符串，否则会报错 json: cannot unmarshal bool into Go struct field ConfigFile.features of type string
          buildkit = "true";
        };
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
        credsStore = "osxkeychain";
      };
    };

    home = {
      sessionVariables = {
        DOCKER_HUB_TOKEN = "$(cat ${config.sops.secrets.DOCKER_HUB_TOKEN.path})";
      };

      shellAliases = {
        runlike = "uvx runlike";
        autocompose = "uvx --from docker-autocompose autocompose";
      };
    };
  };
}
