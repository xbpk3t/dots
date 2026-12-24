{ hardwareProfile }:
let
  profile = hardwareProfile.profileFor;
in
{
  testHardwareProfileUnknown = {
    expr = profile null;
    expected = {
      mode = "bal";
      limits = "baseline";
    };
  };

  testHardwareProfile1GiB = {
    expr = profile 1;
    expected = {
      mode = "steady";
      limits = "baseline";
    };
  };

  testHardwareProfile2GiB = {
    expr = profile 2;
    expected = {
      mode = "steady";
      limits = "baseline";
    };
  };

  testHardwareProfile4GiB = {
    expr = profile 4;
    expected = {
      mode = "bal";
      limits = "baseline";
    };
  };

  testHardwareProfile6GiB = {
    expr = profile 6;
    expected = {
      mode = "perf";
      limits = "baseline";
    };
  };

  testHardwareProfile32GiB = {
    expr = profile 32;
    expected = {
      mode = "perf";
      limits = "baseline";
    };
  };

  testHardwareProfile64GiB = {
    expr = profile 64;
    expected = {
      mode = "perf";
      limits = "high";
    };
  };
}
