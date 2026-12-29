{ lib, ... }:
let
  fleet = import ./fleet { inherit lib; };
  kernelTuning = import ./kernel-tuning.nix { inherit lib; };
  systemdHardening = import ./systemd-hardening.nix;
  desktopPowerProfile = import ./meta/facts/desktop-power-profile.nix { inherit lib; };
  hardwareProfile = import ./hardware-profile.nix { inherit lib; };
  nixCacheSettings = import ./nix-cache-settings.nix { inherit fleet; };
  pkgsFacts = import ./meta/facts/pkgs.nix;
  pkgsMeta = args: (pkgsFacts args).packages;
  svc = import ./meta/facts/svc.nix;
  svcView = import ./meta/deriv/svc.nix { inherit lib; };
  homeKeysView = import ./meta/deriv/home-keys.nix { inherit lib; };
  pkgsViews = import ./meta/deriv/pkgs-views.nix;
  precommitTools = args: (pkgsViews args).precommit;
  infraTools = args: (pkgsViews args).infra;
  ciTools = args: (pkgsViews args).ci;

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
    pkgsFacts
    pkgsMeta
    svc
    svcView
    homeKeysView
    pkgsViews
    precommitTools
    infraTools
    ciTools
    relativeToRoot
    ;
}
