{ drift }:
{
  testInventoryValid = {
    expr = drift.valid;
    expected = true;
  };

  testResticIsExtend = {
    expr = drift.inventory.restic-backup.status;
    expected = "extend";
  };

  testPnpmIsAccepted = {
    expr = drift.inventory.pnpm-config.status;
    expected = "accepted";
  };

  testDaguPackageIsCandidate = {
    expr = drift.inventory.dagu-package.status;
    expected = "candidate";
  };

  testArchonPackageIsCandidate = {
    expr = drift.inventory.archon-package.status;
    expected = "candidate";
  };

  testArchonHmUnits = {
    expr = drift.inventory.archon-hm.units;
    expected = [
      "archon-wake"
      "archon-serve"
      "archon-cleanup"
      "archon-worktrees-sync"
    ];
  };

  testAcceptedHasReason = {
    expr = builtins.all (entry: entry.status != "accepted" || (entry.reason or "") != "") (
      builtins.attrValues drift.inventory
    );
    expected = true;
  };

  testNixosOverridesAreExtend = {
    expr = [
      drift.inventory.mihomo-nixos.status
      drift.inventory.sing-box-nixos.status
      drift.inventory.nezha-nixos.status
    ];
    expected = [
      "extend"
      "extend"
      "extend"
    ];
  };
}
