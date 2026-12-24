{
  ...
}:
{
  imports = [ ../../../_base/sm-vps/default.nix ];

  modules = {
    sm.sops.enable = true;

    infra = {
      singbox-server.enable = true;
      status-page.enable = true;
    };
  };
}
