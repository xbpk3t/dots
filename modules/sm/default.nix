# ⚠️ 通用坑：environment.etc 对「已存在的 unmanaged 路径」默认静默跳过
# （激活日志 "Unmanaged path already exists"，需 replaceExisting=true 才覆盖；
# timezone 就是栽在这个坑上——声明了但没生效，见 i18n.nix）。
# 因此：声明任何 distro 已存在的路径（/etc/timezone、/etc/localtime、/etc/shells、
# /etc/nftables.conf、/etc/ssh/ssh_config 等）都必须显式 replaceExisting=true。
{
  config,
  lib,
  ...
}:
{
  _file = ./default.nix;

  options.modules.sm.shared = lib.mkEnableOption ''
    shared-host mode: disable global side effects that would affect other tenants
    (system sops, sshd hardening drop-in, userborn)
  '';

  # userborn 会重写 /etc/passwd 并把 root shell 指向 store bash，共享机上会
  # 影响其他租户；由 shared 统一定义，host 不需要再记一条手写开关。
  config = lib.mkIf config.modules.sm.shared {
    # 普通优先级覆盖 system-manager 的 mkDefault true。
    services.userborn.enable = false;
  };

  # Nix 自身配置由 Determinate Nix 管（/etc/nix/nix.conf + nix.custom.conf）；
  # 不要启用 sm 的 nix.enable：会用 replaceExisting 覆写 nix.conf，抹掉 Determinate 配置。
  #
  # 全部模块常驻 import（option 声明永远存在）：
  #   - 命名统一为 modules.* 布局（对齐 darwin/nixos 轨）：
  #       modules.networking.* — 客户端（mihomo）
  #       modules.infra.*       — 服务端/服务角色（singbox-server）
  #   - shared 差异收敛到「config 主体」：各模块内部用
  #     lib.mkIf (!config.modules.sm.shared) / lib.mkIf (config ? sops)
  #     门控依赖 sops/tailscale 的部分，shared 下不求值。
  #   - system-manager 的 option 存在性检查不解析 mkIf 条件（定义无论真假都会注册），
  #     因此 option 必须常驻；hosts 文件的 enable 开关也统一 modules.* 命名。
  # 模块文件由消费者 (hosts/sm-vps/_base) 用 import-tree 收集；
  # 本文件只保留 options/config。
}
