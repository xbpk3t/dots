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
  ++ [ (inputs.import-tree (mylib.relativeToRoot "home/base")) ];

  modules = {
    mw = {
      db = {
        sqlite.enable = true;
        duckdb.enable = true;
      };
    };
    works.devops.git.enable = true;
    langs.ts.enable = true;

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
