{
  pkgs,
  config,
  lib,
  ...
}:
let
  cfg = config.modules.langs.golang.runtime;
in
{
  config = lib.mkIf cfg.enable {

    programs.go = {
      enable = true;

      package = pkgs.go;

      env = {
        GOROOT = "${pkgs.go}/share/go";

        GOPATH = "${config.home.homeDirectory}/go";

        GOPRIVATE = "*.corp.example.com,rsc.io/private";

        GOPROXY = "https://goproxy.cn,direct";
        GOSUMDB = "sum.golang.google.cn";

        GOMODCACHE = "${config.home.homeDirectory}/go/pkg/mod";

        GO111MODULE = "on";

        CGO_ENABLED = "0";
      };
    };
  };
}
