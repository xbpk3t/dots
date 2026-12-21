# NixOS 桌面类型层的 home 开关。
#
# 口径（N2-A）：macos-ws 当前全集 − Darwin-only（colima / modules.darwin.*）
# ＋ 旧 nixos-ws 独有项（ms.k8s、ms.gateway.grpc、xdg）。
# 节点只写差异；想整类调整改这里。
{ inputs, mylib, ... }:
{
  imports = [
    (mylib.relativeToRoot "secrets/default.nix")
    (inputs.import-tree (mylib.relativeToRoot "home/core"))
    (inputs.import-tree (mylib.relativeToRoot "home/base"))
    (inputs.import-tree (mylib.relativeToRoot "home/nixos"))
  ];

  # nix develop / nix-shell 默认只能进 bash；nix-your-shell 包一层 wrapper，
  # 让它们直接进当前的 zsh。开关就是 HM 自带的 programs.nix-your-shell.enable，
  # 不再另包一层 modules.* 同名开关（那只是把同一个 bool 抄两遍）。
  # zsh 集成默认跟随 home.shell.enableZshIntegration（默认 true），无需重复写。
  # VPS 不装，desktop / mac 装，所以放在 host 类型层而不是 home/core。
  programs.nix-your-shell.enable = true;

  modules = {
    # 漂移检测：扫 ~/.local/bin 等目录，只打一行摘要 + 写 JSON。
    # 白名单用 knownBins，已知暂不处理的用 ignoreGlobs。
    os.stray-bins.enable = true;

    infra = {
      baseline.enable = true;
      nix-tools = {
        enable = true;
        packaging.enable = true;
        analysis.enable = true;
      };
      k8s = {
        enable = true;
        core.enable = true;
        cluster.enable = true;
      };
      helm.enable = true;
      cf.enable = true;
      rclone.enable = true;
      tailscale-token.enable = true;
    };

    os = {
      baseline.enable = true;
      disk.enable = true;
      gpg.enable = true;
      network.enable = true;
      ssh.enable = true;
      # 旧 nixos-ws 显式关闭 adb/fastboot 工具集；需要时在节点覆盖。
      android.enable = false;
      nh.enable = true;
      networking.enable = true;
      helix.enable = true;
      yazi.enable = true;
      ssh-hosts.enable = true;
      # Rex：Linux 侧只有 server（没有客户端）。Mac 上的 rex-app 通过 SSH 连过来；
      # personal server 是 user service，靠上面 default.nix 的 linger 常驻。
      rex.enable = true;
      fetch = {
        enable = true;
        driver = "macchina";
      };
      # herdr-app：桌面 app。配置文件默认**不纳管**（settings.json 是 GUI 双向写的），
      # 只有 files/herdr-app 里真实存在的 keys.json / layouts/ 等才逐条目链回工作树。
      # 边界与 NOTE 见 home/base/works/devops/herdr-app.nix。
      # herdr-core 不在这里装：它的包/wrapper 走 first-contact 的 ~/.local/bin。
      herdr-app.enable = true;
      journalctl.enable = true;
      taskfile.enable = true;
      cntr.enable = true;
      lazydocker.enable = true;
    };

    mw.db.enable = true;

    devops = {
      quality.enable = true;
      media.enable = true;
      diagram.enable = true;
      gh.enable = true;
      lazygit.enable = true;
      worktrunk.enable = true;
      git-extras.enable = true;
      gitlab.enable = true;
      tf = {
        enable = true;
        opentofu.enable = true;
        terramate.enable = true;
        lint.enable = true;
        ansible.enable = true;
      };
      hunk.enable = false;
      # 评审 agent diff 的另一个入口：tuicr（见 home/base/works/devops/tuicr.nix）。
      # 和 hunk 并存：hunk 在 agent 会话里随改随看，tuicr 提交前一次性评审。
      tuicr.enable = true;
    };

    desktop = {
      stylix.enable = true;
      gnome.enable = true;
      # Raycast 风格启动器；GNOME 扩展 + 快捷键一并由该模块管理。
      vicinae.enable = true;
      # mpv：yazi 的 play opener 依赖它；mime 绑定见 home/nixos/xdg.nix。
      media.mpv.enable = true;
      # chromium：AI 工具链（opencli / MCP / CDP / Playwright）优先适配 chrome 系。
      # 注意此开关此前全仓无人打开，配置一直是死代码（CHANGES-TODO T2）。
      chromium.enable = true;
      # 旧 nixos-ws 显式关闭；需要时在节点覆盖。
      zed.enable = false;
      ghostty.enable = false;
      firefox.enable = false;
    };

    AI = {
      apm.enable = true;
      ocr.enable = true;
      codex.enable = false;
      claude = {
        enable = true;
        permissionMode = "yolo";
      };
      dsh.enable = false;
      dagu = {
        enable = true;
        schedulerPort = 0;
      };
      skills.enable = true;
      deja.enable = true;
      mcp.isDesktop = true;
    };

    langs = {
      baseline.enable = true;
      golang = {
        enable = true;
        gotools.enable = true;
      };
      markdown.enable = true;
      pandoc.enable = true;
      python.enable = true;
      # NOTE(size-gate): rust 工具链当前 deny（独占 ~1.5 GiB，见
      # taskfile/nix/size-budgets.yaml）。要写 Rust 用 `nix develop` 的 devShell。
      rust.enable = false;
      treefmt.enable = true;
      ts.enable = true;
      lsp.enable = true;
    };

    mw = {
      gateway = {
        enable = true;
        caddy.enable = true;
        grpc.enable = true;
      };
    };

    langs.golang.scaffolding.enable = true;

    works = {
      crawler.enable = true;
      recon.enable = true;
      test.enable = true;
      cicd = {
        gh-actions.enable = true;
        fluxcd.enable = true;
      };
    };

    zzz.enable = true;
    xdg.enable = true;
  };
}
