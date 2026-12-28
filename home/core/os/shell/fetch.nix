{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.os.fetch;

  driverPkg =
    {
      inherit (pkgs) microfetch macchina;
    }
    .${cfg.driver};
in
{
  options.modules.os.fetch.enable = lib.mkEnableOption "system fetch alias";

  options.modules.os.fetch.driver = lib.mkOption {
    type = lib.types.enum [
      "microfetch"
      "macchina"
    ];
    default = "microfetch";
    description = "Backend used by the `ff` shell alias.";
  };

  config = lib.mkIf cfg.enable {
    home.packages = lib.optionals (cfg.driver == "microfetch") [ pkgs.microfetch ];

    programs.zsh.shellAliases.ff = lib.mkDefault (lib.getExe driverPkg);

    programs.macchina = lib.mkIf (cfg.driver == "macchina") {
      enable = true;

      settings = {
        theme = "ff";

        show = [
          "Host"
          "Distribution"
          "Kernel"
          "Packages"
          "Shell"
          "DesktopEnvironment"
          "WindowManager"
          "Machine"
          "Processor"
          "ProcessorLoad"
          "Memory"
          "DiskSpace"
          "Resolution"
          "Battery"
          "GPU"
          "Uptime"
          "Terminal"
          "Backlight"
        ];

        disks = [ "/" ];

        memory_percentage = true;
        disk_space_percentage = true;
      };

      themes.ff = {
        separator = "->";
        spacing = 2;
        key_color = "Magenta";
        separator_color = "Cyan";

        keys = {
          host = "User";
          distro = "OS";
          de = "Desktop";
          disk_space = "Disk";
          backlight = "Brightness";
        };
      };
    };
  };
}
