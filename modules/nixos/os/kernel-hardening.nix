# 其中 kernel.kptr_restrict 由 sysctl.nix 固定为 1，这里刻意不改成 2：
# 值为 2 时，perf/BPF 采样记录到的内核地址会被抹掉，采出来的 profile 直接
# 不可用，而且事后无法恢复（信息在采样那一刻就没了）。VPS 同样保持 1 ——
# 公网机器的暴露面已由 dmesg_restrict=1 + perf_event_paranoid=2 覆盖。
{
  config,
  lib,
  ...
}:
let
  cfg = config.modules.os.kernelHardening;
in
{
  options.modules.os.kernelHardening = {
    enable = (lib.mkEnableOption "kernel hardening beyond the fleet default") // {
      default = true;
    };
  };

  config = lib.mkMerge [
    {
      boot.kernel.sysctl = {
        "fs.protected_symlinks" = 1;
        "fs.protected_hardlinks" = 1;
        # FIFO / 普通文件保护。内核初值是 0；NixOS 上为 1 是 systemd 的
        # /etc/sysctl.d/50-default.conf 给的 —— 不是内核默认。
        # 不用 2：2 会额外覆盖 group-writable 且带 sticky 的目录，
        # 桌面共享目录 / 容器挂载点上会误伤正常写入。
        "fs.protected_fifos" = 1;
        "fs.protected_regular" = 1;

        "kernel.yama.ptrace_scope" = 1;
      };
    }

    (lib.mkIf cfg.enable {
      boot.kernel.sysctl = {
        # 关掉非特权 BPF。2 = 需要重启/重新挂载才能由管理员打开，
        # 比 1（一次性关闭）更难被本地提权顺手打开。
        # Nix 构建与 rootless 容器走 user namespace，不受影响。
        "kernel.unprivileged_bpf_disabled" = 2;

        "net.core.bpf_jit_harden" = 1;

        "vm.unprivileged_userfaultfd" = 0;
      };

      boot.blacklistedKernelModules = [
        "ax25"
        "netrom"
        "rose"
        "adfs"
        "affs"
        "befs"
        "bfs"
        "efs"
        "freevxfs"
        "hfs"
        "hpfs"
        "jfs"
        "minix"
        "nilfs2"
        "omfs"
        "qnx4"
        "qnx6"
        "sysv"
        "ufs"
      ];
    })
  ];
}
