{ lib, config, ... }:
let
  cfg = config.modules.os.openssh;
in
{
  options.modules.os.openssh.enable = lib.mkEnableOption "OpenSSH server baseline";

  config = lib.mkIf cfg.enable {
    services.openssh = {
      enable = true;
      openFirewall = true;
      settings = {
        PermitRootLogin = "prohibit-password";
        PasswordAuthentication = false;

        LogLevel = "VERBOSE";
        SyslogFacility = "AUTHPRIV";

        MaxAuthTries = 3;
        LoginGraceTime = "30s";
        MaxStartups = "10:30:100";
        MaxSessions = 10;

        UseDns = false;
        Ciphers = [
          "aes256-ctr"
          "chacha20-poly1305@openssh.com"
        ];
        TCPKeepAlive = true;
        AllowTcpForwarding = "yes";

        GatewayPorts = "no";
        PermitTunnel = false;
        PubkeyAuthentication = true;

        Compression = false;
        ClientAliveInterval = 120;
        ClientAliveCountMax = 20;

        StreamLocalBindUnlink = true;

        RekeyLimit = "1G 1h";

        X11Forwarding = lib.mkDefault false;
        AllowAgentForwarding = false;
        KbdInteractiveAuthentication = false;
      };
    };
    environment.enableAllTerminfo = true;
  };
}
