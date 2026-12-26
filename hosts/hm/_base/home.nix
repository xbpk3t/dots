{
  config,
  inputs,
  lib,
  mylib,
  ...
}:
{
  imports = [
    (mylib.relativeToRoot "home/hm")
    (mylib.relativeToRoot "secrets/default.nix")
    (mylib.relativeToRoot "home/hm/mihomo.nix")
    (inputs.import-tree (mylib.relativeToRoot "home/base"))
  ];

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
      fetch = {
        enable = true;
        driver = "microfetch";
      };

      helix.enable = true;
      shell.dev-env.enable = false;
      system.monitor.enable = true;
      nixos = {
        nix-unit.enable = true;
      };
    };

    langs = {
      # PA 的持久卷是 819200 inode 的 XFS project quota（字节从来不是瓶颈），
      # 所以按组裁剪：主技术栈（Go / TS / Python）保留，桌面向的工具链和
      # LSP 组不开。新增分组不会自动进入这里（原 lsp 用显式 groups 列表）。
      pnpm.enable = true;
      golang = {
        enable = true;
        test.enable = false;
        tools.enable = false;
      };

      nix = {
        format.enable = true;
        lint.enable = true;
        # lsp.enable = true;
      };

      python.enable = true;

      ts = {
        enable = true;
        tools.enable = false;
      };
    };

    hm.nezha.enable = true;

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
