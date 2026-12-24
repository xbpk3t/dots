{ desktopPowerProfile }:
let
  settings = desktopPowerProfile.mkSettings;
in
{
  testPowerProfileUnknownThrows = {
    expr = builtins.tryEval (settings [ "nope" ]);
    expected = {
      success = false;
      value = false;
    };
  };

  testPowerProfileAllGroupsPresent = {
    expr = builtins.attrNames (settings [
      "perf"
      "bal"
      "steady"
    ]);
    expected = [
      "CPU_BOOST_ON_AC"
      "CPU_BOOST_ON_BAT"
      "CPU_BOOST_ON_SAV"
      "CPU_ENERGY_PERF_POLICY_ON_AC"
      "CPU_ENERGY_PERF_POLICY_ON_BAT"
      "CPU_ENERGY_PERF_POLICY_ON_SAV"
      "CPU_SCALING_GOVERNOR_ON_AC"
      "CPU_SCALING_GOVERNOR_ON_BAT"
      "CPU_SCALING_GOVERNOR_ON_SAV"
      "PLATFORM_PROFILE_ON_AC"
      "PLATFORM_PROFILE_ON_BAT"
      "PLATFORM_PROFILE_ON_SAV"
      "WIFI_PWR_ON_AC"
      "WIFI_PWR_ON_BAT"
      "WIFI_PWR_ON_SAV"
    ];
  };

  testPowerProfilePerfValues = {
    expr = {
      governor = (settings [ "perf" ]).CPU_SCALING_GOVERNOR_ON_AC;
      boost = (settings [ "perf" ]).CPU_BOOST_ON_AC;
    };
    expected = {
      governor = "performance";
      boost = 1;
    };
  };

  testPowerProfileSteadyValues = {
    expr = {
      governor = (settings [ "steady" ]).CPU_SCALING_GOVERNOR_ON_SAV;
      boost = (settings [ "steady" ]).CPU_BOOST_ON_SAV;
    };
    expected = {
      governor = "powersave";
      boost = 0;
    };
  };
}
