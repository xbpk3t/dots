{
  pkgs,
  lib,
  mylib,
  config,
  ...
}:
let
  cfg = config.modules.works.recon;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  options.modules.works.recon.enable =
    lib.mkEnableOption "recon tools (nmap / naabu / subfinder / httpx / dnsx)";

  config.home.packages = lib.optionals cfg.enable g.works.pwn.recon;
}
