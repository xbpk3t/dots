{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.modules.os.BPF;
in
{
  options.modules.os.BPF.enable = lib.mkEnableOption "bpftools (Linux only)";

  config.home.packages =
    with pkgs;
    lib.optionals (cfg.enable && stdenv.hostPlatform.isLinux) [
      bpftools
    ];
}
