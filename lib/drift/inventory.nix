# 本地实现的唯一清单。只登记“有生命周期风险、值得审计”的实现，
# 不登记每个普通 option。
#
# status 语义：
#   candidate  上游已有候选，需要人决定是否迁移
#   accepted   已确认保留（必须写 reason）
#   extend     上游模块已启用，本地只是 override/drop-in，不算替代候选
#   pass/fail/unknown/loose/skipped 由 runner 产出，不写在 inventory
{
  restic-backup = {
    kind = "service";
    track = "hm";
    subject = "restic";
    units = [ "restic-backup" ];
    source = "hosts/nixos-vps/agt/home.nix";
    upstream = "home-manager";
    status = "candidate";
    reason = "HM services.restic.backups covers repository/passwordFile/paths/exclude/timerConfig";
  };

  dagu-hm = {
    kind = "service";
    track = "hm";
    subject = "dagu";
    units = [
      "dagu-scheduler"
      "dagu-web"
    ];
    source = "home/base/AI/dagu.nix";
    upstream = "home-manager";
    status = "accepted";
    reason = "no HM module; custom session env and DAG paths";
  };

  mihomo-hm = {
    kind = "service";
    track = "hm";
    subject = "mihomo";
    units = [ "mihomo" ];
    source = "home/hm/mihomo.nix";
    upstream = "home-manager";
    status = "accepted";
    reason = "no HM module; sm/hm-only PA needs custom TUN and sops wiring";
  };

  nezha-hm = {
    kind = "service";
    track = "hm";
    subject = "nezha";
    units = [ "nezha-agent" ];
    source = "home/hm/nezha.nix";
    upstream = "home-manager";
    status = "accepted";
    reason = "no HM module; hm-only PA user unit";
  };

  wslg-nixos = {
    kind = "service";
    track = "nixos";
    subject = "wslg";
    units = [ "wslg-wayland-link" ];
    source = "hosts/_base/nixos-wsl/default.nix";
    upstream = "nixpkgs";
    status = "accepted";
    reason = "custom WSLg integration; no upstream module";
  };

  pnpm-config = {
    kind = "config-file";
    track = "hm";
    subject = "pnpm";
    paths = {
      linux = "pnpm/config.yaml";
      darwin = "Library/Preferences/pnpm/config.yaml";
    };
    source = "home/base/langs/pnpm-config.yaml";
    upstream = "home-manager";
    # SchemaStore 的 pnpm schema 描述的是 pnpm-workspace.yaml 的内容形状；
    # 全局 config.yaml 使用同一套 settings 键，因此可直接校验内容。
    schema = {
      url = "https://www.schemastore.org/pnpm-workspace.json";
      format = "yaml";
      source = "schemastore";
    };
    probe = {
      cmd = [
        "pnpm"
        "config"
        "get"
        "minimum-release-age"
      ];
      expect = "10080";
      where = "ci";
    };
    status = "candidate";
    reason = "HM programs.pnpm has no config.yaml option; schema+probe cover effective config";
  };

  mihomo-nixos = {
    kind = "service";
    track = "nixos";
    subject = "mihomo";
    units = [ "mihomo" ];
    source = "modules/nixos/infra/mihomo-client.nix";
    upstream = "nixpkgs";
    status = "extend";
    reason = "services.mihomo enabled; local unit overrides serviceConfig/after/wants/partOf/bindsTo";
  };

  sing-box-nixos = {
    kind = "service";
    track = "nixos";
    subject = "sing-box";
    units = [ "sing-box" ];
    source = "modules/nixos/infra/singbox-server.nix";
    upstream = "nixpkgs";
    status = "extend";
    reason = "services.sing-box enabled; local unit only overrides after/wants";
  };

  nezha-nixos = {
    kind = "service";
    track = "nixos";
    subject = "nezha";
    units = [
      "nezha"
      "nezha-agent"
    ];
    source = "modules/nixos/infra/nezha.nix";
    upstream = "nixpkgs";
    status = "extend";
    reason = "wraps upstream services.nezha/services.nezha-agent; no local systemd unit";
  };

  healthchecks-ping = {
    kind = "service";
    track = "nixos";
    subject = "healthchecks-ping";
    units = [ "healthchecks-ping" ];
    source = "modules/nixos/infra/healthchecks.nix";
    upstream = "nixpkgs";
    status = "accepted";
    reason = "dead-man-switch client; no generic upstream module";
  };

  memwatch = {
    kind = "service";
    track = "nixos";
    subject = "memwatch";
    units = [ "memwatch" ];
    source = "modules/nixos/os/memwatch.nix";
    upstream = "nixpkgs";
    status = "accepted";
    reason = "host-local memory-pressure helper; no upstream module";
  };

  nezha-darwin = {
    kind = "service";
    track = "darwin";
    subject = "nezha";
    units = [ "nezha-agent" ];
    source = "modules/darwin/infra/nezha.nix";
    upstream = "nix-darwin";
    status = "accepted";
    reason = "nix-darwin has no nezha module";
  };

  mihomo-darwin = {
    kind = "service";
    track = "darwin";
    subject = "mihomo";
    units = [ "mihomo-tun" ];
    source = "modules/darwin/networking/mihomo-client.nix";
    upstream = "nix-darwin";
    status = "accepted";
    reason = "nix-darwin has no mihomo module";
  };

  sm-units = {
    kind = "service";
    track = "sm";
    subject = "system-manager";
    units = [
      "mihomo"
      "sing-box"
      "sm-firewall"
      "sm-nix-gc"
      "sm-status-generator"
      "sm-tailscale-exitnode"
      "sm-vps-managed-marker"
      "sops-install-secrets"
    ];
    source = "modules/sm";
    upstream = "none";
    status = "accepted";
    reason = "system-manager has no standard upstream module set";
  };

  dagu-package = {
    kind = "package";
    track = "nixpkgs";
    subject = "dagu";
    marker = "dagu";
    source = "pkgs/dagu/default.nix";
    upstream = "nixpkgs";
    status = "candidate";
    reason = "local package kept until nixpkgs lands dagu";
  };

  dimcode-package = {
    kind = "package";
    track = "nixpkgs";
    subject = "dimcode";
    marker = "dimcode";
    source = "pkgs/dimcode/default.nix";
    upstream = "nixpkgs";
    status = "candidate";
    reason = "upstream publishes an npm alpha; local package kept until nixpkgs lands it";
  };
}
