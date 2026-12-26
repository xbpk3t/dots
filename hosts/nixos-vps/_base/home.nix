{
  hostMeta,
  inputs,
  mylib,
  ...
}:
{
  imports = [
    (inputs.import-tree (mylib.relativeToRoot "home/core"))
    (mylib.relativeToRoot "secrets/default.nix")
  ]
  ++ map mylib.relativeToRoot [
    "home/base/os/shell/herdr-core.nix"
    "home/base/os/shell/rex/default.nix"
    "home/base/os/shell/yazi.nix"
    "home/base/langs/lsp.nix"
    "home/base/os/shell/helix.nix"
    "home/base/ai/apm.nix"
    "home/base/ai/claude.nix"
    "home/base/ai/pi.nix"
    "home/base/ai/deja.nix"
    "home/base/ai/skills.nix"
    "home/base/ai/dagu.nix"
    "home/base/os/docker/cntr.nix"
    "home/base/os/docker/lazydocker.nix"
    "home/base/os/journalctl.nix"
    "home/base/os/taskfile.nix"
    "home/base/works/devops/gh.nix"
    "home/base/works/devops/lazygit.nix"
    "home/base/works/devops/worktrunk.nix"
    "home/base/works/devops/gitlab.nix"
  ];

  modules = {
    mw.db.tools.enable = true;
    works.devops.git.enable = true;

    os = {
      nh.enable = true;
      helix.enable = true;
      herdr-core.enable = true;
      system.monitor.enable = true;
      build-tool.enable = true;
      cntr.enable = true;
      lazydocker.enable = true;
      rex-server.enable = true;
    };

    AI = {
      apm.enable = true;
      claude.enable = true;
      pi.enable = true;
      skills.enable = true;
      deja.enable = true;
      dagu = {
        enable = true;
        web.enable = false;
        host = hostMeta.tailscale.ip;
        port = 8081;
        schedulerPort = 8091;
      };
    };
  };
}
