{
  config,
  lib,
  pkgs,
  mylib,
  ...
}:
let
  cfg = config.modules.works.pwn;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  # host:
  #   modules.works.pwn.enable = true;
  #
  # ⚠️ 安全/红队工具较重：metasploit ~938M、impacket ~89M、gophish ~16M。按需开启。
  options.modules.works.pwn = with lib; {
    enable = mkEnableOption "security/pwn tools (metasploit / impacket / gophish / chisel)";
  };

  config = lib.mkIf cfg.enable {
    home.packages =
      g.works.pwn.penetration ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.snort ];
  };
}
