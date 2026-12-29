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

      psmisc
      # 全仓无引用，暂不启用。
      # systemd-manager-tui
    ];
  };
}
