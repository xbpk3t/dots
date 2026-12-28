{
  config,
  lib,
  ...
}:
let
  cfg = config.modules.os.container.docker;
in
{
  imports = [ ./auth.nix ];

  config = lib.mkIf cfg.enable {
    modules.os.docker-auth.enable = true;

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
      shellAliases = {
        runlike = "uvx runlike";
        autocompose = "uvx --from docker-autocompose autocompose";
      };
    };
  };
}
