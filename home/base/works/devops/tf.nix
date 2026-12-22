{
  pkgs,
  lib,
  mylib,
  config,
  ...
}:
let
  cfg = config.modules.works.devops.terraform.lsp;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  config = lib.mkMerge [
    {

      # 注意：保持无条件 definition（空列表也算），否则选项 default 会重新生效。
      # Terraform LSP 包，供 zed/helix 等 IDE 使用
      modules.langs.lsp.packages = lib.optionals cfg.enable g.works.devops.terraform.lsp;

      # 包清单见 lib/meta/deriv/pkgs-views.nix 的 infra view（与 devShells.infra 同源）；
      # 原 tf 模块的 opentofu.enable 组合安装 opentofu + terranix，这里以 leaf 默认组合保留。
      modules.works.devops.terraform.terranix.enable =
        lib.mkIf config.modules.works.devops.terraform.opentofu.enable (lib.mkDefault true);
    }
  ];
}
