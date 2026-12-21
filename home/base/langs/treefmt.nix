{
  mylib,
  lib,
  config,
  ...
}:
let
  cfg = config.modules.langs.treefmt;
  leaf = config.modules.works.cicd.pre-commit.formatter;
in
{
  # 分组开关：默认全开，保持其他 host 的现状；小配额 host 可按组裁剪。
  options.modules.langs.treefmt = {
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

  config = lib.mkIf leaf.enable {

    # formatters.enable = false 会让已部署的 treefmt.toml 指向不存在的命令；
    # 真不想装时请同时关掉 works.cicd.pre-commit.formatter.enable，而不是只关这一组。
    assertions = [
      {
        assertion = cfg.formatters.enable;
        message = "modules.works.cicd.pre-commit.formatter.enable = true 且 modules.langs.treefmt.formatters.enable = false 时 treefmt.toml 的 taplo/kdlfmt/stylua 会缺失；请同时关闭 works.cicd.pre-commit.formatter.enable，或保持 formatters 开启。";
      }
    ];

    # treefmt.toml 声明的 formatter 必须齐全（nixfmt/tofu/terramate/shfmt/
    # stylua/taplo/kdlfmt）；声明即依赖，与 lib/meta/deriv/pkgs-views.nix 的 pre-commit
    # view 口径一致。HM buildEnv 按 store path 去重，重复引用无害。
    modules = {
      os = {
        nix-tools.format.enable = lib.mkIf cfg.formatters.enable (lib.mkDefault true);
        shell-tools.format.enable = lib.mkIf cfg.formatters.enable (lib.mkDefault true);
      };
      langs = {
        langs = {
          format.enable = lib.mkIf cfg.formatters.enable (lib.mkDefault true);
          lint.enable = lib.mkIf cfg.linters.enable (lib.mkDefault true);
        };
        lua.format.enable = lib.mkIf cfg.formatters.enable (lib.mkDefault true);
        yaml = {
          format.enable = lib.mkIf cfg.formatters.enable (lib.mkDefault true);
          lint.enable = lib.mkIf cfg.linters.enable (lib.mkDefault true);
        };
      };
      works.devops.terraform = {
        opentofu.enable = lib.mkIf cfg.formatters.enable (lib.mkDefault true);
        terramate.enable = lib.mkIf cfg.formatters.enable (lib.mkDefault true);
      };
    };

    # ruff 由 langs.python.lint / pre-commit 工具集安装，
    # miller 由 langs.langs.cli 安装；它们不是 treefmt.toml
    # 的 formatter，放在这里只会制造重复来源。

    # Deploy linter configs globally from .github/linters/
    home.file.".config/linters" = {
      source = mylib.relativeToRoot ".github/linters";
      recursive = true;
    };
  };
}
