{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.modules.infra.baseline;
in
{
  options.modules.infra.baseline.enable =
    lib.mkEnableOption "base CLI (openssh / openssl / age / sops)";

  config.home.packages = lib.optionals cfg.enable (
    with pkgs;
    [
      openssh
      openssl
      age
      sops
    ]
  );
}
