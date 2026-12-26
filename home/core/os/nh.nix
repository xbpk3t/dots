{
  config,
  lib,
  ...
}:
let
  cfg = config.modules.os.nh;
in
{
  options.modules.os.nh.enable =
    lib.mkEnableOption "Nix helper tools (nix-index / comma / nh; adds nix-tools CLI + langs.nix lint leaves)";

  config = lib.mkIf cfg.enable {
    modules = {
      os.nix-tools.cli.enable = lib.mkDefault true;
      langs.nix.lint.enable = lib.mkDefault true;
    };

    programs = {
      nix-index = {
        enable = true;
      };

      nix-index-database = {

        comma = {
          enable = true;
        };
      };

      nh = {
        enable = true;
        clean = {
          enable = true;
          extraArgs = [
            "--keep-since"
            "7d"
            "--keep"
            "5"
          ];
        };
        flake = "${config.home.homeDirectory}/Desktop/dots";
      };
    };
  };
}
