{
  config,
  lib,
  ...
}:
let
  cfg = config.modules.os.container.docker;
in
{
  config = lib.mkIf cfg.enable {
    programs.docker-cli = {
      enable = true;

      settings = {
        features = {
          # 注意应该是字符串，否则会报错 json: cannot unmarshal bool into Go struct field ConfigFile.features of type string
          buildkit = "true";
        };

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
