{
  config,
  lib,
  userMeta,
  ...
}:
let
  inherit (lib) mkIf mkMerge optionals;
  inherit (userMeta) username;
  cfg = config.modules.os.vm;
in
{
  options.modules.os.vm = {
    enable = lib.mkEnableOption "virtualisation baseline (docker / podman / libvirt)";

    docker.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Enable the Docker daemon. Hosts that should not run it can disable
        this without affecting the rest of the virtualisation baseline.
      '';
    };

    forwardFilter = {
      enable = lib.mkEnableOption "forward filtering for container/VM traffic";

      extraAllowedDestinations = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [ "100.66.22.92/32" ];
        description = ''
          Destinations explicitly allowed through the forwarding filter.
          Use this only for service IPs that containers/VMs must reach;
          RFC1918, tailnet and link-local destinations are denied by default.
        '';
      };
    };
  };

  config = lib.mkIf cfg.enable {
    boot.kernelModules = [ "vfio-pci" ];

    # 容器/VM forwarding 硬化（opt-in per host）。
    # 默认拒绝转发到 RFC1918 / tailnet / link-local；只放行容器出公网、
    # 容器互通和 host 显式登记的 service IP。需要 nftables backend，
    # 因为 networking.firewall.filterForward 只在该 backend 下生效。
    networking = lib.mkIf cfg.forwardFilter.enable {
      nftables.enable = true;
      firewall = {
        filterForward = true;
        extraForwardRules = ''
          iifname { "docker0", "podman0", "virbr0" } oifname { "docker0", "podman0", "virbr0" } accept
          iifname "br-*" oifname "br-*" accept
          iifname "ve-*" oifname "ve-*" accept

          iifname { "docker0", "podman0", "virbr0" } ip daddr != { 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16, 100.64.0.0/10, 169.254.0.0/16 } accept
          iifname { "docker0", "podman0", "virbr0" } ip6 daddr != { fc00::/7, fe80::/10, fd7a:115c:a1e0::/48 } accept
          iifname "br-*" ip daddr != { 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16, 100.64.0.0/10, 169.254.0.0/16 } accept
          iifname "br-*" ip6 daddr != { fc00::/7, fe80::/10, fd7a:115c:a1e0::/48 } accept
          iifname "ve-*" ip daddr != { 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16, 100.64.0.0/10, 169.254.0.0/16 } accept
          iifname "ve-*" ip6 daddr != { fc00::/7, fe80::/10, fd7a:115c:a1e0::/48 } accept

          ${lib.concatMapStringsSep "\n" (
            cidr:
            "iifname { \"docker0\", \"podman0\", \"virbr0\" } ip daddr ${cidr} accept\n"
            + "iifname \"br-*\" ip daddr ${cidr} accept\n"
            + "iifname \"ve-*\" ip daddr ${cidr} accept"
          ) cfg.forwardFilter.extraAllowedDestinations}
        '';
      };
    };

    virtualisation = {
      podman.enable = false;
      docker = {
        # mkDefault：若 host 定义 oci-containers，nixpkgs 会按需把 Docker
        # 打开；不能用普通赋值，否则 docker.enable=false + containers 会
        # 变成 defined-multiple-times 的 hard eval conflict。
        enable = lib.mkDefault cfg.docker.enable;

        daemon = {
          settings = {
            log-driver = "journald";
            registry-mirrors = [
              "https://dockerproxy.com"
              "https://docker.m.daocloud.io"
              "https://hub-mirror.c.163.com"
              "https://mirror.ccs.tencentyun.com"
            ];
          };
        };

        autoPrune = {
          enable = true;
          dates = "weekly";
          flags = [ "--all" ];
        };
      };

      oci-containers.backend = "docker";
    };

    users.groups = mkMerge [
      (mkIf config.virtualisation.docker.enable { docker = { }; })
      (mkIf config.virtualisation.podman.enable { podman = { }; })
      (mkIf config.virtualisation.libvirtd.enable { libvirtd = { }; })
    ];

    users.users."${username}".extraGroups =
      optionals config.virtualisation.docker.enable [ "docker" ]
      ++ optionals config.virtualisation.podman.enable [ "podman" ]
      ++ optionals config.virtualisation.libvirtd.enable [ "libvirtd" ];
  };
}
