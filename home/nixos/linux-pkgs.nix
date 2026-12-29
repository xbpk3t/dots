{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.modules.os.linux-pkgs;
in
{
  config = lib.mkIf cfg.enable {
    home.packages = with pkgs; [
      bpftools
      iputils
      nexttrace
      nftables
      ngrep
      nvme-cli
      psmisc
      # snort
      tshark
    ];
  };
}
