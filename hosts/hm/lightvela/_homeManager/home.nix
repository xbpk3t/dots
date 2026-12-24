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
    "home/hm/mihomo.nix"

    "home/base/os/shell/direnv.nix"
    "home/base/os/shell/helix.nix"
    "home/base/os/nix-tools.nix"

    "home/base/ai/apm.nix"
    "home/base/ai/claude.nix"
    "home/base/ai/dimcode.nix"
    "home/base/ai/codex.nix"
    "home/base/ai/dsh.nix"
    "home/base/ai/dagu.nix"
    "home/base/ai/deja.nix"
    "home/base/ai/ocr.nix"
    "home/base/ai/opencode.nix"
    "home/base/ai/skills.nix"
  ]
  ++ [ (inputs.import-tree (mylib.relativeToRoot "home/base/langs")) ];

  home = {
    # Claude Code 2.1.325 refuses bypassPermissions when getuid()==0 unless
    # IS_SANDBOX=1. The PA is the vendor's systemd-nspawn sandbox and root is
    # the only authorized account; declaring it here avoids a second HM user
    # plus duplicate sops credentials just for the root check.
    sessionVariables.IS_SANDBOX = "1";
  };

  sops.age.keyFile = lib.mkForce "${config.home.homeDirectory}/.config/sops/age/keys.txt";

  modules = {
    works = {
      cicd.pre-commit.formatter.enable = true;
      devops.git = {
        enable = true;
        tuicr.enable = false;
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

      golang = {
        enable = true;
        codegen.enable = false;
        release.enable = false;
        test.enable = false;
        gotools.enable = false;
        scaffolding.enable = false;
      };

      python.enable = true;

      ts = {
        enable = true;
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
