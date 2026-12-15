{
  pkgs,
  mylib,
  lib,
  config,
  ...
}:
let
  cfg = config.modules.langs.treefmt;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  # 分组开关：默认全开，保持其他 host 的现状；小配额 host 可按组裁剪。
  options.modules.langs.treefmt = {
    enable = lib.mkEnableOption "treefmt + linters/formatters";

    # .github/linters/treefmt.toml 声明的 formatter 必须真实存在，否则
    # treefmt 在匹配到对应文件时会报 "command not found"。stylua 也在这里
    # 安装（它只被 treefmt 消费，不再跟着 lua 语言组走）。
    formatters.enable =
      lib.mkEnableOption "formatters declared in treefmt.toml (taplo / kdlfmt / stylua)"
      // {
        default = true;
      };

    linters.enable = lib.mkEnableOption "linters (typos / yamllint)" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    # formatters.enable = false 会让已部署的 treefmt.toml 指向不存在的命令；
    # 真不想装时请同时关掉 treefmt.enable，而不是只关这一组。
    assertions = [
      {
        assertion = cfg.formatters.enable;
        message = "modules.langs.treefmt.formatters.enable = false 时 treefmt.toml 的 taplo/kdlfmt/stylua 会缺失；请同时关闭 modules.langs.treefmt.enable，或保持 formatters 开启。";
      }
    ];

    home.packages =
      g.works.cicd.pre-commit.formatter
      # treefmt.toml 声明的 formatter 必须齐全（nixfmt/tofu/terramate/shfmt/
      # stylua/taplo/kdlfmt）；声明即依赖，与 lib/meta/deriv/pkgs-views.nix 的 pre-commit
      # view 口径一致。HM buildEnv 按 store path 去重，重复引用无害。
      ++ lib.optionals cfg.formatters.enable (
        g.os.nix-tools.format
        ++ g.langs.langs.format
        ++ g.langs.lua.format
        ++ g.langs.yaml.format
        ++ g.os.shell-tools.format
        ++ g.works.devops.terraform.opentofu
        ++ g.works.devops.terraform.terramate
      )
      ++ lib.optionals cfg.linters.enable (g.langs.langs.lint ++ g.langs.yaml.lint);

    # ruff 由 modules.langs.lsp 的 python 组 / pre-commit 工具集安装，
    # miller 由 modules.langs.baseline.miller 安装；它们不是 treefmt.toml
    # 的 formatter，放在这里只会制造重复来源。

    # Deploy linter configs globally from .github/linters/
    home.file.".config/linters" = {
      source = mylib.relativeToRoot ".github/linters";
      recursive = true;
    };
  };
}
