{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.os.herdr-app;

  rawDir = "${cfg.repoRoot}/files/herdr-app";

  topFiles = [
    "keys.json"
    "programs.json"
    "AGENTS.local.md"
  ];

  entryDirs = [
    "layouts"
    "mods"
    "themes"
  ];

  existing = lib.filter (name: builtins.pathExists (rawDir + "/${name}")) topFiles;

  existingEntries =
    dir:
    let
      dirPath = rawDir + "/${dir}";
    in
    if !(builtins.pathExists dirPath) then
      [ ]
    else
      lib.filter (name: !(lib.hasPrefix "." name)) (builtins.attrNames (builtins.readDir dirPath));
in
{
  options.modules.os.herdr-app = {
    enable = lib.mkEnableOption "Herdr desktop app (config files symlinked back into the repo when present)";

    repoRoot = lib.mkOption {
      type = lib.types.str;
      default = "${config.home.homeDirectory}/Desktop/dots";
      description = ''
        Absolute path of the dots checkout that holds `files/herdr-app/`.
        Defaults to the main checkout; override with a worktree path when you
        want to version config from `.worktrees/<name>/files/herdr-app`.

        Must be an absolute runtime path — a nix path value would be copied
        into the store and mkOutOfStoreSymlink would point at a read-only copy.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.herdr-app
    ];

    home.file = lib.mkMerge [
      (lib.listToAttrs (
        map (name: {
          name = ".config/herdr-app/${name}";
          value = {
            source = config.lib.file.mkOutOfStoreSymlink (rawDir + "/${name}");
            force = true;
          };
        }) existing
      ))
      (lib.mkMerge (
        map (
          dir:
          lib.listToAttrs (
            map (entry: {
              name = ".config/herdr-app/${dir}/${entry}";
              value = {
                source = config.lib.file.mkOutOfStoreSymlink (rawDir + "/${dir}/${entry}");
                force = true;
              };
            }) (existingEntries dir)
          )
        ) entryDirs
      ))
    ];
  };
}
