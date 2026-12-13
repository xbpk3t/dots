use std/assert
use ../base/mod.nu [with-temp-dir]
use ./upstream.nu [classify definition-hits scan-source subject-of unit-pattern]

assert equal (subject-of "restic-backup") "restic"
assert equal (subject-of "dagu-scheduler") "dagu"
assert equal (subject-of "mihomo-tun") "mihomo"
assert equal (subject-of "unknown-unit") "unknown-unit"

with-temp-dir {|dir|
    let src = ($dir | path join "modules")
    mkdir $src
    '
{ lib, ... }:
{
  options.programs.foo.enable = lib.mkEnableOption "foo";
  config.systemd.user.services.foo = { };
}
' | save ($src | path join "foo.nix")

    let option_hits = (scan-source $src 'programs\.foo')
    let unit_hits = (scan-source $src (unit-pattern "foo"))
    assert ($option_hits | is-not-empty)
    assert ($unit_hits | is-not-empty)

    # restic-backup 不能命中 restic-backups-${name}
    'serviceName = "restic-backups-${name}";' | save ($src | path join "restic.nix")
    assert ((scan-source $src (unit-pattern "restic-backup")) | is-empty)

    let service = { kind: "service", status: "candidate" }
    assert equal (classify $service $option_hits $unit_hits) "full"

    let config_file = { kind: "config-file", status: "candidate" }
    assert equal (classify $config_file $option_hits []) "partial"
    assert equal (classify $config_file [] []) "none"

    let extend = { kind: "service", status: "extend" }
    assert equal (classify $extend $option_hits $unit_hits) "extend"

    # news 文件不能作为 option 证据；报告必须指向真正的 module 定义。
    mkdir ($src | path join "misc/news")
    mkdir ($src | path join "programs")
    'programs.bar = { };' | save ($src | path join "misc/news/bar.nix")
    'programs.bar = { };' | save ($src | path join "programs/bar.nix")
    let bar_hits = (definition-hits $src "bar")
    assert equal ($bar_hits | length) 1
    assert ($bar_hits.0?.file | str contains "programs/bar.nix")
}
print 'upstream-test: ok'
