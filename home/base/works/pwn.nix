{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.works.pwn.penetration;
in
{
  # ⚠️ 安全/红队工具较重：metasploit ~938M、impacket ~89M、gophish ~16M。按需开启。
  # 旧 options 描述还提到 metasploit（实际 facts works.pwn.penetration = gophish / mimikatz /
  # impacket / chisel）；snort 为 Linux-only exception，保留在这里。
  config = lib.mkIf cfg.enable {

    home.packages = lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.snort ];
  };
}
