{
  config,
  globals,
  hostMeta,
  inputs,
  lib,
  mylib,
  pkgs,
  stateVersion,
  userMeta,
  ...
}:
let
  inherit (globals.networking) nameservers;
  diskDevice = lib.attrByPath [ "disko" "devices" "disk" "vda" "device" ] "/dev/vda" config;
in
{
  imports = [
    # 平台/角色基线：capability 树由 group base 拥有，节点 import 本组 base
    # 并写 delta；sops secret set 由节点自行选择（full 或 minimal）。
    inputs.sops-nix.nixosModules.sops
    inputs.disko.nixosModules.disko
    (inputs.import-tree ../../../modules/nixos/os)
    (inputs.import-tree ../../../modules/nixos/infra)
    ./disko.nix
    ./hardware.nix
  ];

  # 启动契约：initrd 必须能认出 virtio 根盘（/dev/vda）；否则 reboot 后卡在
  # by-partlabel/NIXOS_ROOT（2026-04-28 两台 VPS 同时失联的形态）。
  #
  # Why 写在 base 的 default.nix：
  #   - 所有 VPS 共用这一份，不需要每台 meta.nix 重复声明；
  #   - 和 hardware.nix 的模块列表分文件，删列表不会连同契约一起消失；
  #   - 断言的是「生效值」（config.*），不是源码文本，所以 facter 接管、
  #     列表被删、上游默认列表变化都会在 eval 期红。
  assertions = [
    {
      assertion =
        let
          effective = config.boot.initrd.availableKernelModules ++ config.boot.initrd.kernelModules;
        in
        builtins.all (m: builtins.elem m effective) [
          "virtio_pci"
          "virtio_blk"
          "virtio_scsi"
          "virtio_net"
        ];
      message = ''
        VPS initrd 缺少 virtio 驱动：reboot 后会卡在 by-partlabel/NIXOS_ROOT。
        检查 hosts/_base/nixos-vps/hardware.nix 的 boot.initrd.*（见 2026-04-28 复盘）。
      '';
    }
  ];

  # VM 没有硬件 watchdog（启动日志：Failed to open any watchdog device）。
  # softdog 用内核定时器模拟 /dev/watchdog，systemd Manager 会周期性喂狗；
  # 用户态被内存回收饿死、PID1 也调度不上时，超时后由 softdog 强制重启。
  # 注意它依赖内核定时器，防不了内核彻底锁死；只是「活着但假死」的兜底。
  boot.kernelModules = [ "softdog" ];

  # 引导器与 vpsLayout 是同一套假设：grub 装到 vda、ESP 挂 /boot/efi。
  # 若 host 同时 import desktop base 并关掉 vpsLayout，引导配置必须一起
  # 关掉，否则 grub 会往 /dev/vda 装、ESP 路径却指向 desktop 布局的 /boot。
  boot.loader = lib.mkIf config.modules.disk.vpsLayout.enable {
    systemd-boot.enable = lib.mkForce false;
    efi.canTouchEfiVariables = lib.mkForce false;
    efi.efiSysMountPoint = lib.mkForce "/boot/efi";
    grub = {
      enable = true;
      device = diskDevice;
      efiSupport = true;
      efiInstallAsRemovable = true;
    };
  };

  networking = {
    # hostName 由 den.batteries.hostname 从 host entity 注入（hostMeta.hostName）。
    useDHCP = true;
    inherit nameservers;
    useHostResolvConf = lib.mkForce false;

    # VPS firewall policy。port 22 由 services.openssh.openFirewall 放行。
    firewall = {
      enable = true;
      logRefusedConnections = true;
    };
  };

  services = {
    resolved = {
      enable = true;
      settings.Resolve.FallbackDNS = nameservers;
    };

    # 角色相关默认值：host 用普通赋值覆盖，不需要 mkForce。
    cron.enable = lib.mkDefault false;
  };

  modules = {
    systemd.manager.watchdog = {
      enable = true;
      # 默认 15s 对 4G/1G VM 太激进；60s 兼顾兜底与避免正常抖动误重启。
      runtimeSec = "60s";
    };

    os = {
      earlyoom.enable = true;
      fhs.enable = true;
      journald.enable = true;
      logind.enable = true;
      ntp.enable = true;
      openssh.enable = true;
      # 登录资源限制：VPS 使用保守 baseline（core=0）。
      limits.enable = true;
      vm = {
        enable = true;
        forwardFilter.enable = true;
      };
    };

    # 所有 VPS 角色都加入 tailnet；DERP / exitNode 由各自 host 显式开启。
    networking = {
      tailscale = {
        enable = lib.mkDefault true;
        exitNode = lib.mkDefault false;
      };
      mihomo-client = {
        enable = lib.mkDefault false;
        # VPS 可能跑 agent / 抓取任务，需要直达国内站点。
        # 这是 role-level policy：所有 VPS 继承，个别 host 可用 mkForce/mkBefore 覆盖。
        extraRules = [
          "DOMAIN-SUFFIX,zhihu.com,DIRECT"
          "DOMAIN-SUFFIX,bilibili.com,DIRECT"
        ];
      };
    };

    # 公共 Nix 管理设置；VPS 只保留签名相关差异。
    infra = {
      fail2ban.enable = true;

      # 所有 VPS 默认向 dev 上的 Gatus 推送磁盘/待重启/systemd/unit/comin 检查；
      # 关键 unit 基线来自 comin 模块，host 只声明自己的 extraHealthUnits。
      gatus.check = {
        enable = lib.mkDefault true;
        disk.enable = lib.mkDefault true;
        rebootPending.enable = lib.mkDefault true;
        comin.enable = lib.mkDefault config.modules.infra.comin.enable;
      };

      nix-tools = {
        enable = lib.mkDefault true;

        # 3 代 + 7 天：日常回滚够用；更久的历史用 git revert + redeploy。
        gc = {
          keepGenerations = 3;
          maxAge = "7d";
          dates = "*-*-* 04:00:00";
          minFree = 2000000000;
          maxFree = 8000000000;
          optimise = true;
        };
      };

      singbox-server.enable = lib.mkDefault false;

      # Nezha roles come from the fleet registry: exactly one node declares
      # nezha.hub = true, and every VPS runs an agent. The dashboard
      # address is derived from that hub node, not hardcoded here.
      nezha = {
        hub = {
          enable = lib.mkDefault (hostMeta.nezha.hub or false);
        };
        agent = {
          enable = true;
          server = mylib.fleet.nezha.server;
        };
      };
    };
  };

  nix = {
    # 签名校验：所有 substituter 都带可验证的签名（cache.nixos.org、
    # 各 cachix、自建 niks3 用 dots-cache-1）。关掉它等于让任意 substituter
    # 都能往 store 里塞内容，没有必要。
    #
    # 注意：deploy-rs 时代这里曾是 false，因为 deploy-rs 本地构建的
    # home-manager-path 没有签名；现在 vps 的部署走 comin（本机 switch），
    # 不经过远程构建，这个理由已经不成立。
    settings.require-sigs = true;

    # 不配置远程 builder：deploy-rs 的 remoteBuild=true 让每个节点本地构建。
    # agent 侧用 max-jobs=1/cores=1 控制内存（见 hosts/nixos-vps/agt）。
  };

  fonts.fontconfig.enable = lib.mkDefault false;

  programs = {
    command-not-found.enable = lib.mkDefault false;
    nix-ld.enable = lib.mkDefault false;
  };

  # VPS 无固件需求。
  hardware.enableRedistributableFirmware = lib.mkForce false;

  system = {
    autoUpgrade.enable = lib.mkForce false;
    stateVersion = lib.mkDefault stateVersion;
  };

  # 不用 scheduled upgrade，避免和声明式部署冲突。
  systemd = {
    services."nixos-upgrade".enable = lib.mkForce false;
    timers."nixos-upgrade".enable = lib.mkForce false;
  };

  # dagu / Chromium / Xvfb 都是 user service；linger 让它们在无人登录时启动。
  # agt 的 deploy key 只下发到 VPS：它能 root 部署 dev/agt，但进不了
  # Mac/homelab/USB。adminKeys 仍由 user-group.nix 统一管理。
  users.users = {
    ${userMeta.username} = {
      linger = true;
      openssh.authorizedKeys.keys = lib.mkAfter globals.auth.deployKeys;
    };
    root.openssh.authorizedKeys.keys = lib.mkAfter globals.auth.deployKeys;
  };

  # 所有 VPS 角色都是 headless：关闭文档产物。
  documentation = {
    enable = lib.mkDefault false;
    doc.enable = lib.mkDefault false;
    info.enable = lib.mkDefault false;
    man.enable = lib.mkDefault false;

    # 关闭 NixOS options 文档生成（options.json），规避 make-options-doc
    # 派生出的 builtins.derivation context 警告。
    nixos.enable = lib.mkDefault false;
  };

  # headless VPS 只需要常用终端 terminfo；保持显式列表，避免 all-terminfo
  # 把桌面终端包也拖进 closure。
  environment = {
    enableAllTerminfo = lib.mkForce false;
    systemPackages = [
      pkgs.ghostty.terminfo
      pkgs.kitty.terminfo
      pkgs.tmux.terminfo
      pkgs.wezterm.terminfo
      pkgs.foot.terminfo
    ];
  };

  # freedesktop/XDG 组件主要服务桌面环境；headless VPS 关闭。
  xdg = {
    autostart.enable = lib.mkDefault false;
    icons.enable = lib.mkDefault false;
    menus.enable = lib.mkDefault false;
    mime.enable = lib.mkDefault false;
    sounds.enable = lib.mkDefault false;
  };
}
