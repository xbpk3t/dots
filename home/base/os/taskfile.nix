{
  config,
  lib,
  mylib,
  pkgs,
  ...
}:
let
  runner = config.modules.os.build-tool.go-task;
  make = config.modules.os.build-tool.makefile;
in
{
  config = lib.mkIf (runner.enable || make.enable) {

    home = {
      file."taskfile" = {
        source = mylib.relativeToRoot "taskfile";
        recursive = true;
        force = true;
      };

      file."Taskfile.yml" = {
        source = pkgs.writeText "taskfile-global.yml" ''
          ---
          version: "3"

          includes:
            all:
              taskfile: taskfile/Taskfile.yml
              flatten: true
        '';
        force = true;
      };

      shellAliases = {
        "tg" = "task -g";
        "tgg" = "task -t ~/Desktop/dots/taskfile/Taskfile.yml";
      };
    };
  };
}
