{ lib, config, ... }:
let
  cfg = config.modules.darwin.sec;
in
{
  options.modules.darwin.sec.enable =
    lib.mkEnableOption "macOS security baseline (PAM / sudo / CA certs)";

  config.security = lib.mkIf cfg.enable {
    pam = {
      services = {
        sudo_local = {
          enable = true;
          touchIdAuth = true;
          watchIdAuth = true;
        };
      };
    };

    sudo.extraConfig = builtins.readFile ../infra/sudo.conf;

    pki = {
      installCACerts = true;
      certificateFiles = [
      ];

      # 2026-10 eMudhra / Comodo AAA Services root 私钥泄露事件。
      # nixpkgs cacert 移除该根证书后删除本条目。
      # https://emudhra.we-have-a-problem.com/
      caCertificateBlacklist = [ "Comodo AAA Services root" ];
    };
  };

}
