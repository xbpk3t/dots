{ lib, ... }:
let
  # LUC-645 Phase 4: 配置实例化已移交 den（见 modules/den/instantiate.nix）。
  # 旧构造器 nixosSystem / macosSystem / homeStandalone / systemManager 已删除，
  # 这里只保留与框架无关的领域逻辑与派生视图。
  #
  # 跨机拓扑 registry（node-keyed）
  fleet = import ./fleet { inherit lib; };
  kernelTuning = import ./kernel-tuning.nix { inherit lib; };
  systemdHardening = import ./systemd-hardening.nix;
  desktopPowerProfile = import ./meta/facts/desktop-power-profile.nix { inherit lib; };
  hardwareProfile = import ./hardware-profile.nix { inherit lib; };
  nixCacheSettings = import ./nix-cache-settings.nix { inherit fleet; };
  # pkgs inventory：package 归属单一事实来源（对齐 docs data/gh shelf → topic → slice）
  pkgsMeta = import ./meta/facts/pkgs.nix;
  # 跨 slice 的 flatten view 属派生层，只吃 facts/pkgs.nix。
  pkgsViews = import ./meta/deriv/pkgs-views.nix;
  precommitTools = args: (pkgsViews args).precommit;
  infraTools = args: (pkgsViews args).infra;
  ciTools = args: (pkgsViews args).ci;

  # use path relative to the root of the project
  relativeToRoot = lib.path.append ../.;
in
{
  inherit
    fleet
    kernelTuning
    systemdHardening
    desktopPowerProfile
    hardwareProfile
    nixCacheSettings
    pkgsMeta
    pkgsViews
    precommitTools
    infraTools
    ciTools
    relativeToRoot
    ;
}
