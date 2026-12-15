{
  pkgs,
  lib,
  mylib,
  config,
  ...
}:
let
  cfg = config.modules.mw.gateway;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  options.modules.mw.gateway = {
    enable = lib.mkEnableOption "API gateway tools";

    caddy.enable = lib.mkEnableOption "Caddy (validate/fmt)";

    grpc.enable = lib.mkEnableOption "gRPC tooling (grpcurl / buf / protoc-gen-go-grpc)";
  };

  config.home.packages = lib.optionals cfg.enable (
    lib.optionals cfg.caddy.enable g.mw.gateway.caddy ++ lib.optionals cfg.grpc.enable g.mw.gateway.grpc
  );
}
