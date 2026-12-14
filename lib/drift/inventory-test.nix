# nix-unit suite：drift inventory 契约。
#
# 只断言“数据形状与状态语义”，不碰上游、不跑 probe；那些在
# .taskfile/.nu/drift/*-test.nu 里测。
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
