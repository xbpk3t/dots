{
  config,
  lib,
  mylib,
  pkgs,
  ...
}:
let
  cfg = config.modules.devops.git-extras;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  options.modules.devops.git-extras.enable =
    lib.mkEnableOption "git extras (extras / stats / commit / security tools + delta pager)";

  config = lib.mkIf cfg.enable {
    home.packages =
      g.works.devops.git.extras
      ++ g.works.devops.git.stats
      ++ g.works.devops.git.commit
      ++ g.works.devops.git.security;

    # delta 是 diff-so-fancy 的超集（语法高亮、行内差异、并排），
    # 同时接管 git blame/diff/log/show 的 pager 与交互式 staging 的 diff filter。
    programs.delta = {
      enable = true;
      enableGitIntegration = true;
    };
  };
}
