{ ... }:
{
  imports = [
    ../../_base/home.nix
  ];

  modules = {
    # 试用期只在 mba 开。
    os.sesh.enable = true;
    AI.opencli.enable = true;
  };
}
