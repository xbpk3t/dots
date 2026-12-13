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

  testResticIsCandidate = {
    expr = drift.inventory.restic-backup.status;
    expected = "candidate";
  };

  testAcceptedHasReason = {
    expr = builtins.all (entry: entry.status != "accepted" || (entry.reason or "") != "") (
      builtins.attrValues drift.inventory
    );
    expected = true;
  };

  testPnpmSchemaUrl = {
    expr = drift.inventory.pnpm-config.schema.url;
    expected = "https://www.schemastore.org/pnpm-workspace.json";
  };

  testPnpmProbeExpect = {
    expr = drift.inventory.pnpm-config.probe.expect;
    expected = "10080";
  };

  testNixosOverridesAreExtend = {
    expr = [
      drift.inventory.mihomo-nixos.status
      drift.inventory.sing-box-nixos.status
    ];
    expected = [
      "extend"
      "extend"
    ];
  };
}
