{
  pkgs,
  ...
}:
{
  environment.systemPackages = with pkgs; [
    psmisc
    systemd-manager-tui
  ];
}
