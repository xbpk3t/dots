{
  restic-backup = {
    kind = "service";
    track = "hm";
    subject = "restic";
    units = [ "restic-backups-agt" ];
    source = "hosts/nixos-vps/agt/home.nix";
    status = "extend";
    reason = "services.restic.backups.agt enabled; local adds rclone PATH + sops-nix ordering";
  };

  dagu-hm = {
    kind = "service";
    track = "hm";
    subject = "dagu";
    units = [
      "dagu-scheduler"
      "dagu-web"
    ];
    source = "home/base/ai/dagu.nix";
    status = "accepted";
    reason = "no HM module; custom session env and DAG paths";
  };

  archon-hm = {
    kind = "service";
    track = "hm";
    subject = "archon";
    units = [
      "archon-wake"
      "archon-serve"
      "archon-cleanup"
    ];
    source = "home/base/ai/archon.nix";
    status = "accepted";
    reason = "no HM module; wake/serve continuation services with HM PATH and sops ordering, plus merged-worktree cleanup timer";
  };

  archon-postgres-nixos = {
    kind = "service";
    track = "nixos";
    subject = "archon-postgres";
    units = [
      "archon-postgres"
      "archon-postgres-setup"
    ];
    source = "modules/nixos/infra/archon-postgres.nix";
    status = "accepted";
    reason = "dedicated PostgreSQL instance for the shared Archon install; nixpkgs has no multi-instance services.postgresql";
  };

  deja-hm = {
    kind = "service";
    track = "hm";
    subject = "deja";
    units = [ "deja-sync" ];
    source = "home/base/ai/deja.nix";
    status = "accepted";
    reason = "no HM module; llm-agents package plus custom peer-pull timer";
  };

  mihomo-hm = {
    kind = "service";
    track = "hm";
    subject = "mihomo";
    units = [ "mihomo" ];
    source = "home/hm/mihomo.nix";
    status = "accepted";
    reason = "no HM module; sm/hm-only PA needs custom TUN and sops wiring";
  };

  nezha-hm = {
    kind = "service";
    track = "hm";
    subject = "nezha";
    units = [ "nezha-agent" ];
    source = "home/hm/nezha.nix";
    status = "accepted";
    reason = "no HM module; hm-only PA user unit";
  };

  wslg-nixos = {
    kind = "service";
    track = "nixos";
    subject = "wslg";
    units = [ "wslg-wayland-link" ];
    source = "hosts/_base/nixos-wsl/default.nix";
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
    source = "home/base/langs/pnpm.nix";
    status = "accepted";
    reason = "programs.pnpm manages package/PNPM_HOME; config.yaml inline in pnpm.nix because HM has no config option";
  };

  mihomo-nixos = {
    kind = "service";
    track = "nixos";
    subject = "mihomo";
    units = [ "mihomo" ];
    source = "modules/nixos/infra/mihomo-client.nix";
    status = "extend";
    reason = "services.mihomo enabled; local unit overrides serviceConfig/after/wants/partOf/bindsTo";
  };

  sing-box-nixos = {
    kind = "service";
    track = "nixos";
    subject = "sing-box";
    units = [ "sing-box" ];
    source = "modules/nixos/infra/singbox-server.nix";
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
    status = "extend";
    reason = "wraps upstream services.nezha/services.nezha-agent; no local systemd unit";
  };

  gatus-push = {
    kind = "service";
    track = "nixos";
    subject = "gatus-push";
    units = [ "gatus-push" ];
    source = "modules/nixos/infra/gatus.nix";
    status = "accepted";
    reason = "host-side Gatus external-endpoint push; no upstream module";
  };

  memwatch = {
    kind = "service";
    track = "nixos";
    subject = "memwatch";
    units = [ "memwatch" ];
    source = "modules/nixos/os/memwatch.nix";
    status = "accepted";
    reason = "host-local memory-pressure helper; no upstream module";
  };

  nezha-darwin = {
    kind = "service";
    track = "darwin";
    subject = "nezha";
    units = [ "nezha-agent" ];
    source = "modules/darwin/infra/nezha.nix";
    status = "accepted";
    reason = "nix-darwin has no nezha module";
  };

  mihomo-darwin = {
    kind = "service";
    track = "darwin";
    subject = "mihomo";
    units = [ "mihomo-tun" ];
    source = "modules/darwin/networking/mihomo-client.nix";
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
    status = "accepted";
    reason = "system-manager has no standard upstream module set";
  };

  dagu-package = {
    kind = "package";
    track = "nixpkgs";
    subject = "dagu";
    marker = "dagu";
    source = "pkgs/dagu/default.nix";
    status = "candidate";
    reason = "local package kept until nixpkgs lands dagu";
  };

  archon-package = {
    kind = "package";
    track = "nixpkgs";
    subject = "archon";
    marker = "archon";
    source = "pkgs/archon/default.nix";
    status = "candidate";
    reason = "upstream ships Bun-compiled release binaries; local package (CLI/plugins plus serveAssets output) kept until nixpkgs lands archon";
  };

  dimcode-package = {
    kind = "package";
    track = "nixpkgs";
    subject = "dimcode";
    marker = "dimcode";
    source = "pkgs/dimcode/default.nix";
    status = "candidate";
    reason = "upstream publishes an npm alpha; local package kept until nixpkgs lands it";
  };

  mq-package = {
    kind = "package";
    track = "nixpkgs";
    subject = "mq";
    marker = "mq";
    source = "pkgs/mq/default.nix";
    status = "candidate";
    reason = "upstream publishes prebuilt binaries; local package kept until nixpkgs lands mq";
  };

  opencli-package = {
    kind = "package";
    track = "nixpkgs";
    subject = "opencli";
    marker = "opencli";
    source = "pkgs/opencli/default.nix";
    status = "candidate";
    reason = "upstream publishes an npm package; local package kept until nixpkgs lands it";
  };
}
