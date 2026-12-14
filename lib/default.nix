{ lib, ... }:
let
  # LUC-645 Phase 4: 配置实例化已移交 den（见 modules/den/instantiate.nix）。
  # 旧构造器 nixosSystem / macosSystem / homeStandalone / systemManager 已删除，
  # 这里只保留与框架无关的领域逻辑与派生视图。
  #
  # 跨机拓扑 registry（node-keyed）
  fleet = import ./fleet { inherit lib; };
  kernelTuning = import ./kernel-tuning.nix { inherit lib; };
  desktopPowerProfile = import ./meta/desktop-power-profile.nix { inherit lib; };
  hardwareProfile = import ./hardware-profile.nix { inherit lib; };
  nixCacheSettings = import ./nix-cache-settings.nix { inherit fleet; };
  # pkgs inventory：package 归属单一事实来源（对齐 docs data/gh shelf → topic → slice）
  pkgsMeta = import ./meta/pkgs.nix;
  # 兼容旧调用名：两个 flatten view 由 pkgs.nix 统一维护。
  precommitTools = args: (pkgsMeta args).views.precommit;
  infraTools = args: (pkgsMeta args).views.infra;

  # use path relative to the root of the project
  relativeToRoot = lib.path.append ../.;
in
{
  inherit
    fleet
    kernelTuning
    desktopPowerProfile
    hardwareProfile
    nixCacheSettings
    pkgsMeta
    precommitTools
    infraTools
    relativeToRoot
    ;
}
