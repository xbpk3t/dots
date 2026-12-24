{
  inputs,
  globals,
}:
let
  customPkgsOverlay = import ../pkgs/overlay.nix;

  mkPkgsFrom =
    nixpkgsInput: system:
    import nixpkgsInput {
      inherit system;
      config = {
        allowUnfree = true;
        nvidia.acceptLicense = true;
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

  genSpecialArgs = system: mylib: {
    inherit inputs mylib globals;
    pkgs = mkPkgs system;
  };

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
