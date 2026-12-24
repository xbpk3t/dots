{ fleet }:
let
  ports = import ./meta/facts/infra-ports.nix;
  inherit (ports) niks3Port;

  # 用 tailnet IP 而不是域名：域名会引入一条 DNS 依赖，而 substituter 在
  # 每台机器每次 nix 操作的关键路径上，不值得为可读性付可用性代价。实测代价
  # 具体是什么：record 变更后，agt 的 mihomo 把旧答案持久化在
  # /var/lib/mihomo/cache.db，清 systemd-resolved 缓存、调 mihomo 的 flush API、
  # 甚至重启进程都不够，必须删掉那个文件才恢复；同期 dev/rn2 是立刻好的。
  devIp = fleet.nodes."nixos-vps-dev".tailscale.ip;
  niks3Url = "http://${devIp}:${toString niks3Port}";

  caches = [
    {
      url = "https://cache.nixos.org";
      key = "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=";
    }
    {
      url = "https://nix-community.cachix.org";
      key = "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs=";
    }
    {
      url = "https://watersucks.cachix.org";
      key = "watersucks.cachix.org-1:6gadPC5R8iLWQ3EUtfu3GFrVY7X6I4Fwz/ihW25Jbv8=";
    }
    {
      url = "https://cache.numtide.com";
      key = "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=";
    }
    {
      url = niks3Url;
      key = "dots-cache-1:7rLGfL7RW4kGLIv+mJnwF7Se/g+27YrgQkhD+1SBuLs=";
    }
  ];

  substituters = map (c: c.url) caches;
  trustedPublicKeys = map (c: c.key) caches;
in
{
  inherit
    substituters
    trustedPublicKeys
    niks3Url
    ;
}
