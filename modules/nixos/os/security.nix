{ lib, ... }:
{
  config = {
    security = {
      auditd.enable = lib.mkDefault false;

      loginDefs = {
        chfnRestrict = "rwh";
        settings = {
          PASS_MAX_DAYS = 90;
          PASS_MIN_DAYS = 7;
          PASS_WARN_AGE = 14;
          ENCRYPT_METHOD = "SHA512";
        };
      };

      # 2026-10 eMudhra / Comodo AAA Services root 私钥泄露事件。
      # nixpkgs cacert 移除该根证书后删除本条目。
      # https://emudhra.we-have-a-problem.com/
      pki.caCertificateBlacklist = [ "Comodo AAA Services root" ];

      sudo.extraConfig = lib.mkAfter ''
        Defaults logfile="/var/log/sudo.log"
      '';
    };

    systemd.coredump.enable = false;
  };
}
