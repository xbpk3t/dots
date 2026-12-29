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
      enable = true;
      devops.git.cr.enable = false;
    };

    os = {
      enable = true;
      helix.enable = true;
      shell.dev-env.enable = false;
      nixos.nix-unit.enable = true;
    };

    langs = {
      enable = true;
      rust.enable = false;
      golang = {
        test.enable = false;
        tools.enable = false;
      };
      ts.tools.enable = false;
      pnpm.enable = true;
      yaml.lsp.enable = false;
    };

    hm.nezha.enable = true;

    AI = {
      apm.enable = true;
      ocr.enable = true;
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
