{
  hostMeta,
  inputs,
  mylib,
  ...
}:
let
  ports = import ../../../lib/meta/facts/infra-ports.nix;
  daguCoordinator = "${
    mylib.fleet.nodes."nixos-vps-dev".tailscale.ip
  }:${toString ports.daguCoordinatorPort}";
in
{
  imports = [
    (mylib.relativeToRoot "secrets/default.nix")
    (inputs.import-tree (mylib.relativeToRoot "home/core"))
    (inputs.import-tree (mylib.relativeToRoot "home/darwin"))
  ];

  programs.nix-your-shell.enable = true;

  modules = {
    os.stray-bins.enable = true;

    infra.enable = true;
    mw.enable = true;
    zzz.enable = true;
    darwin.baseline.enable = true;

    os = {
      enable = true;
      nixos.nix-unit.enable = true;
      system.disk.clean.enable = false;
      shell.dev-env.enable = false;
      gpg.enable = true;
      nh.enable = true;
      helix.enable = true;
      # Neovim：仅供 herdr-app 的 herdr-nvim / herdr-gitview 使用；Helix 仍是默认编辑器。
      nvim.enable = true;
      ssh-hosts.enable = true;
      herdr-app.enable = true;
      cntr.enable = true;
      lazydocker.enable = true;
    };

    works = {
      enable = true;
      crawler.enable = true;
    };

    desktop = {
      stylix.enable = true;
      zed.enable = true;
    };

    AI = {
      apm.enable = true;
      ocr.enable = true;
      claude = {
        enable = true;
        permissionMode = "yolo";
      };
      pi.enable = true;

      # coordinator 在 dev（fleet 派生的 tailnet IP）。
      dagu = {
        enable = true;
        role = "worker";
        worker = {
          coordinators = [ daguCoordinator ];
          id = hostMeta.hostName;
          labels.host = hostMeta.hostName;
        };
      };
      archon = {
        cli.enable = true;
        wake.enable = true;
      };

      skills.enable = true;
      deja.enable = true;
    };

    langs = {
      enable = true;
      rust.enable = false;
      proto.lint.enable = false;
      pnpm.enable = true;
    };

  };
}
