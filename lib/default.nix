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
    pkgsViews
    precommitTools
    infraTools
    ciTools
    relativeToRoot
    ;
}
