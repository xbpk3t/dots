{
  config,
  lib,
  inputs,
  mylib,
  ...
}:
{
  imports = [
    (mylib.relativeToRoot "home/hm")
    (mylib.relativeToRoot "secrets/default.nix")
  ]
  ++ map mylib.relativeToRoot [
    # 透明出网：mihomo TUN（HM user service，复用 lib/mihomo/client-config.nix）。
    "home/hm/mihomo.nix"

    # dev 环境：与 macos-ws / vps-dev 同一套 home/base 开关，节点显式 import。
    "home/base/os/shell/direnv.nix"
    "home/base/works/devops/docs-alfred.nix"
    "home/base/os/shell/helix.nix"
    "home/base/os/nix-tools.nix"

    # host 的 modules.AI.* 开关需要这些 option 定义；不 import dagu
    # （它的顶层 config 引用在 standalone HM 里会触发 infinite recursion）。
    "home/base/ai/apm.nix"
    "home/base/ai/claude.nix"
    "home/base/ai/dimcode.nix"
    "home/base/ai/codex.nix"
    "home/base/ai/dsh.nix"
    "home/base/ai/mcp.nix"
    "home/base/ai/deja.nix"
    "home/base/ai/ocr.nix"
    "home/base/ai/opencode.nix"
    "home/base/ai/skills.nix"
  ]
  ++ [ (inputs.import-tree (mylib.relativeToRoot "home/base/langs")) ];

  # 厂商 PA 当前授权的是 root（hermes-workbench-client）；不建 luck。
  # home.username 由 home/hm/default.nix 从 meta.nix 的 ssh.user 派生；
  # homeDirectory/stateVersion 由 home/core/init.nix 派生。
  home = {
    # Claude Code 2.1.325 refuses bypassPermissions when getuid()==0 unless
    # IS_SANDBOX=1. The PA is the vendor's systemd-nspawn sandbox and root is
    # the only authorized account; declaring it here avoids a second HM user
    # plus duplicate sops credentials just for the root check.
    sessionVariables.IS_SANDBOX = "1";
  };

  # Single fleet secret file; the PA uses the fleet master key.
  # Derive from homeDirectory so a non-root platform user only changes meta.nix.
  sops.age.keyFile = lib.mkForce "${config.home.homeDirectory}/.config/sops/age/keys.txt";

  # `ff` 系统信息入口；其他 host 走 modules.os.fetch，hm 轨也补上。
  modules = {
    devops = {
      # docs-alfred CLIs（flake 提供；开关在 host 层决定装哪些）。
      docs-alfred = {
        enable = true;
        cli = {
          docs-cli.enable = true;
          data-cli.enable = true;
          dots.enable = true;
          skx.enable = true;
          ccx.enable = true;
        };
      };
    };

    works = {
      cicd.pre-commit.formatter.enable = true;
      devops.git = {
        gh-extensions.enable = true;
        tui.enable = true;
        worktree.enable = true;
        extras.enable = true;
        commit.enable = true;
        security.enable = true;
        stats.enable = true;
        forge.enable = true;
      };
    };

    os = {
      nix-tools = {
        format.enable = true;
        lint.enable = true;
        lsp.enable = true;
      };
      fetch = {
        enable = true;
        driver = "microfetch";
      };

      helix.enable = true;
      direnv.tools.enable = false;
      sys-mon.tools.enable = true;
    };

    langs = {
      # PA 的持久卷是 819200 inode 的 XFS project quota（字节从来不是瓶颈），
      # 所以按组裁剪：主技术栈（Go / TS / Python）保留，桌面向的工具链和
      # LSP 组不开。新增分组不会自动进入这里（原 lsp 用显式 groups 列表）。
      cpp.runtime.enable = false;
      lua.runtime.enable = false;
      langs.cli.enable = false;

      # 只装 Go / Python 三个语言服务：gopls / pyright / ruff。
      golang = {
        enable = true;
        # 核心 + lint 保留；codegen / release / test / gotools 按需再开。
        quality.enable = true;
        codegen.enable = false;
        release.enable = false;
        test.enable = false;
        gotools.enable = false;
        scaffolding.enable = false;
        lsp.enable = true;
      };

      python = {
        enable = true;
        lsp.enable = true;
      };

      ts = {
        enable = true;
        # nodejs / pnpm / typescript + lint/format 保留；
        # bun/tsx、npm-check、yaml LSP 不开。
        # 原 runtime.enable=false 控制额外 runtime（tsx/bun），对应新 runtimeExtra leaf；
        # nodejs 仍由 langs.ts.runtime leaf 保留。
        runtimeExtra.enable = false;
        deps.enable = false;
        lsp.enable = false;
      };
    };

    hm.nezha = {
      enable = true;
      uuid = "42ff60cb-0845-4a85-bb67-509475d7e05f";
    };

    AI = {
      apm.enable = true;
      ocr.enable = true;
      dimcode.enable = true;
      claude = {
        enable = true;
        permissionMode = "yolo";
      };
      skills.enable = true;
      deja.enable = true;
      mcp.isDesktop = false;
    };
  };
}
