{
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
    mw.enable = true;
    works.enable = true;
    langs = {
      enable = true;
      rust.enable = false;
      yaml.lsp.enable = false;
    };

    os = {
      enable = true;
      nh.enable = true;
      helix.enable = true;
      herdr-core.enable = true;
      cntr.enable = true;
      lazydocker.enable = true;
    };

    AI = {
      apm.enable = true;
      claude.enable = true;
      pi.enable = true;
      skills.enable = true;
      deja.enable = true;
    };
  };
}
