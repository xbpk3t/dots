# drift：本地声明式实现与上游能力之间的生命周期审计。
#
# 本文件只做契约与校验，不做 I/O：
#   - inventory.nix 是唯一事实源（本地实现 + 状态 + 理由）。
#   - 采集/抓取/probe/报告由 .taskfile/.nu/drift/ 下的 Nushell runner 负责。
#   - CI 入口见 .github/workflows/maintenance.yml（schedule）；不挂 flake checks。
{ lib }:
let
  inventory = import ./inventory.nix;

  statuses = [
    # inventory 决策
    "candidate"
    "accepted"
    "extend"
    # runner 产出
    "pass"
    "fail"
    "unknown"
    "loose"
    "skipped"
  ];

  kinds = [
    "service"
    "config-file"
    "package"
  ];

  tracks = [
    "hm"
    "nixos"
    "darwin"
    "sm"
    "nixpkgs"
  ];

  nonEmpty = value: builtins.isString value && value != "";

  validateEntry =
    id: entry:
    let
      check = condition: message: lib.optional (!condition) "${id}: ${message}";
      kind = entry.kind or null;
    in
    check (builtins.elem kind kinds) "invalid kind"
    ++ check (builtins.elem (entry.track or null) tracks) "invalid track"
    ++ check (builtins.elem (entry.status or null) statuses) "invalid status"
    ++ check (entry ? subject && nonEmpty entry.subject) "missing subject"
    ++ check (entry.status != "accepted" || nonEmpty (entry.reason or "")) "accepted requires reason"
    ++ (
      if kind == "service" then
        check (entry ? units && entry.units != [ ]) "service requires units"
      else
        [ ]
    )
    ++ (
      if kind == "config-file" then
        check (entry ? paths && entry.paths != { }) "config-file requires paths"
      else
        [ ]
    )
    ++ (
      if kind == "package" then
        check (entry ? marker && nonEmpty entry.marker) "package requires marker"
      else
        [ ]
    );

  validationErrors = lib.concatLists (lib.mapAttrsToList validateEntry inventory);
in
{
  inherit
    inventory
    statuses
    kinds
    tracks
    validationErrors
    ;

  schemaVersion = 1;
  valid = validationErrors == [ ];
}
