{
  pkgs,
  config,
  lib,
  mylib,
  ...
}:
let
  cfg = config.modules.langs.golang;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  # statix: 重复的 `options` 键会被报 repeated_keys，这里收成一个 attrset。
  #
  # 分组开关：默认全开，保持其他 host 的现状；小配额 host（如 hm PA）按组裁剪。
  options.modules.langs.golang = {
    enable = lib.mkEnableOption "Go toolchain";

    # 分类1：代码质量与静态分析
    quality.enable =
      lib.mkEnableOption "Go lint/format tools (golangci-lint / goimports-reviser / betteralign)"
      // {
        default = true;
      };

    # 分类2：代码生成与工程脚手架
    codegen.enable =
      lib.mkEnableOption "Go code generation (protoc-gen-go / go-mockery / templ / goctl)"
      // {
        default = true;
      };

    # 分类3：发布、迁移与依赖分析
    release.enable =
      lib.mkEnableOption "Go release/migration tools (go-migrate / go-mod-graph-chart)"
      // {
        default = true;
      };

    # 分类4：测试输出
    test.enable = lib.mkEnableOption "Go test output helper (tparse)" // {
      default = true;
    };

    gotools.enable = lib.mkEnableOption "gotools (present / stringer / goimports 等)";

    # 原 home/base/sys 的 modules.sys.basePackages：只装 go-swag + cobra-cli，
    # 跟 sys 无关，是 Go 的 API/CLI 脚手架，所以并入本模块。
    scaffolding.enable = lib.mkEnableOption "Go API/CLI scaffolding (go-swag / cobra-cli)";
  };

  config = lib.mkIf cfg.enable {
    home.packages =
      g.langs.golang.runtime
      ++ lib.optionals cfg.quality.enable (g.langs.golang.lint ++ g.langs.golang.quality)
      ++ lib.optionals cfg.codegen.enable g.langs.golang.codegen
      ++ lib.optionals cfg.release.enable g.langs.golang.release
      ++ lib.optionals cfg.test.enable g.langs.golang.test
      ++ lib.optionals cfg.gotools.enable g.langs.golang.gotools
      ++ lib.optionals cfg.scaffolding.enable g.langs.golang.scaffolding;

    # Go 运行时和配置
    programs.go = {
      enable = true;

      package = pkgs.go;

      # Go 环境变量设置 (更新为新语法)
      env = {
        # GOROOT 设置 - 确保与 go 版本一致
        # 否则会出现 go env GOROOT 和 go version 显示 golang version 不一致的情况
        GOROOT = "${pkgs.go}/share/go";

        # GOPATH 设置
        GOPATH = "${config.home.homeDirectory}/go";

        # GOPROXY 设置
        GOPRIVATE = "*.corp.example.com,rsc.io/private"; # 私有模块设置

        # Go 代理设置（中国镜像）
        GOPROXY = "https://goproxy.cn,direct";
        GOSUMDB = "sum.golang.google.cn";

        GOMODCACHE = "${config.home.homeDirectory}/go/pkg/mod";

        # Go 模块设置
        GO111MODULE = "on";

        # CGO 设置
        CGO_ENABLED = "0";
      };
    };
  };
}
