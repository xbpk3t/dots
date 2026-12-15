# Shared pkgs construction + specialArgs assembly.
#
# Single source for den host/home instantiation and perSystem pkgs, so both
# build the same globals/mylib/pkgs wiring instead of duplicating it.
#
# Consumers:
#   - outputs/default.nix          (perSystem pkgs for checks/topology)
#   - modules/den/instantiate.nix  (den host/home instantiation)
{
  inputs,
  globals,
}:
let
  customPkgsOverlay = import ../pkgs/overlay.nix;

  # pkgs 构造策略统一收口在这里，避免各 host 重复写 import 配置。
  # 注意：
  # - overlays 统一在这里注入，避免各 host 重复写。
  # - allowUnfree / allowBroken 等策略也统一收口在这里。
  mkPkgsFrom =
    nixpkgsInput: system:
    import nixpkgsInput {
      inherit system;
      config = {
        allowUnfree = true;
        nvidia.acceptLicense = true;
        # 默认禁止 broken packages。
        # Why: broken package 应该是显式例外，而不是整仓默认吞掉风险信号。
        allowBroken = false;

        # gtk2（pname "gtk+"）已被 nixpkgs 标记 broken（计划 27.05 移除），
        # 但 legacy NVIDIA 470 的 nvidia-settings 仍依赖它。按上游建议定点降级为
        # warning；等 nvidia-settings 迁到 gtk3/gtk4 后删除。
        # https://github.com/NixOS/nixpkgs/issues/410814
        problems.handlers."gtk+".broken = "warn";

        enableParallelBuilding = true;
        buildManPages = false;
        buildDocs = false;
      };
      overlays = [
        customPkgsOverlay
        inputs.mcp-servers-nix.overlays.default
        # WowType（fcitx5 addon）用 overlay 而不是 inputs.wowtype.packages.${system}：
        # 它被 fcitx5 进程加载，必须和宿主同一份 pkgs 里的 fcitx5 同源。
        inputs.wowtype.overlays.default
      ];
    };

  mkPkgs = mkPkgsFrom inputs.nixpkgs;

  # 共享给 nixos/darwin/home modules 的基础 specialArgs。
  genSpecialArgs = system: mylib: {
    inherit inputs mylib globals;
    pkgs = mkPkgs system;
  };

  # host-aware specialArgs：在基础 specialArgs 之上补齐当前主机的身份信息。
  # why: user/time/networking 等主机差异数据不应散落在各模块里手写。
  mkSpecialArgs =
    system: mylib: hostMeta:
    (genSpecialArgs system mylib)
    // {
      inherit hostMeta;
      userMeta = globals.identity.user;
      mail = globals.identity.user.mail or null;
      timeMeta = globals.identity.time;
      editorMeta = globals.identity.editor;
      stateVersion = hostMeta.stateVersion or "24.11";
    };
in
{
  inherit
    customPkgsOverlay
    mkPkgs
    mkPkgsFrom
    genSpecialArgs
    mkSpecialArgs
    ;
}
