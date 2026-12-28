{
  inputs,
  ...
}:
{
  imports = [
    (inputs.import-tree ../../../modules/sm)
  ];

  modules.sm = {
    fail2ban.enable = true;
    firewall.enable = true;
    gc.enable = true;
    managed-flag.enable = true;
    packages.enable = true;
    sshd.enable = true;
    systemd.enable = true;
    tailscale.enable = true;
  };
}
