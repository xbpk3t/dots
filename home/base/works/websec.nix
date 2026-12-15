{
  config,
  lib,
  pkgs,
  mylib,
  ...
}:
let
  cfg = config.modules.works.websec;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  # host:
  #   modules.works.websec.enable = true;
  #
  # ⚠️ 安全工具较重：nuclei ~135M、sqlmap ~33M、katana ~66M。按需开启。

  options.modules.works.websec = with lib; {
    enable = mkEnableOption "web security tools (katana / nuclei / sqlmap)";
  };

  config = lib.mkIf cfg.enable {
    home.packages = g.works.websec.tools;
  };
}
