# TLP 1.9+ has three profiles and a naming trap: the parameter suffixes are
# tied to the profile, not to the power source.
#
#   _AC  -> performance profile
#   _BAT -> balanced profile
#   _SAV -> power-saver profile
{ lib }:
let
  profiles = {
    perf = {
      CPU_SCALING_GOVERNOR_ON_AC = "performance";
      CPU_ENERGY_PERF_POLICY_ON_AC = "performance";
      CPU_BOOST_ON_AC = 1;
      PLATFORM_PROFILE_ON_AC = "performance";
      WIFI_PWR_ON_AC = "off";
    };

    bal = {
      CPU_SCALING_GOVERNOR_ON_BAT = "powersave";
      CPU_ENERGY_PERF_POLICY_ON_BAT = "balance_performance";
      CPU_BOOST_ON_BAT = 1;
      PLATFORM_PROFILE_ON_BAT = "balanced";
      WIFI_PWR_ON_BAT = "on";
    };

    steady = {
      CPU_SCALING_GOVERNOR_ON_SAV = "powersave";
      CPU_ENERGY_PERF_POLICY_ON_SAV = "power";
      CPU_BOOST_ON_SAV = 0;
      PLATFORM_PROFILE_ON_SAV = "low-power";
      WIFI_PWR_ON_SAV = "on";
    };
  };

  mkSettings =
    names:
    lib.mergeAttrsList (
      map (
        name:
        if builtins.hasAttr name profiles then
          profiles.${name}
        else
          throw "desktop-power-profile: unknown profile '${name}' (allowed: ${lib.concatStringsSep ", " (builtins.attrNames profiles)})"
      ) names
    );
in
{
  inherit profiles mkSettings;
}
