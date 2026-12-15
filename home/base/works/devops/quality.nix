# Repo-level pre-commit hook runner (home side).
#
# 只负责 pre-commit runner 本体；linter/formatter 二进制由各自 capability group
# 安装（ts/golang/python/markdown、treefmt、cicd、git-extras、tf、gateway、
# nix-tools/nh 等），避免 quality 变成吞掉其他组的 mega-group。
{
  config,
  lib,
  mylib,
  pkgs,
  ...
}:
let
  cfg = config.modules.devops.quality;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  options.modules.devops.quality.enable =
    lib.mkEnableOption "repo quality toolchain (pre-commit runner + link/URL checks)";

  config = lib.mkIf cfg.enable {
    home.packages =
      g.works.cicd.pre-commit.runner ++ g.works.cicd.code-quality.tools ++ g.os.shell-tools.urls;
  };
}
