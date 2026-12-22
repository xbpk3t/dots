#!/usr/bin/env nu

# zzz prompt CLI: route / check / graph / list / stats.
#
# 逻辑在 taskfile/.nu/ai/；这里只做参数解析、输出和退出码。
# 用法：
#   nu skx.nu route <name> [--dir <refs>] [--dry-run]
#   nu skx.nu check [--dir <refs>]
#   nu skx.nu graph [--dir <refs>]
#   nu skx.nu list [--dir <refs>]
#   nu skx.nu stats [--dir <refs>] [--stats <file>] [--json] [--prune] [--dry-run]

use ../../.nu/base/mod.nu [fail err-msg]
use ../../.nu/ai/mod.nu *


def default-dir [] {
    let env_dir = ($env | get -o SKX_DIR | default '')
    if ($env_dir | is-not-empty) {
        $env_dir | path expand --no-symlink
    } else {
        $env.HOME | path join '.claude' 'skills' 'zzz' 'references'
    }
}

def resolve-dir [dir: string] {
    let d = if ($dir | is-empty) { default-dir } else { $dir | path expand --no-symlink }
    if not ($d | path exists) {
        fail $"references dir ($d): no such file or directory"
    }
    if ($d | path type) != 'dir' {
        fail $"references dir ($d) is not a directory"
    }
    $d
}

def default-stats-file [] {
    '~/.claude/zzz-stats.json'
}

def main [] {
    print 'usage: skx <route <name> | check | graph | list | stats> [--dir <references dir>]'
}

def "main route" [name: string, --dir: string = '', --dry-run] {
    let d = (resolve-dir $dir)
    let r = (resolve-prompt $d $name)
    if not $r.ok {
        let names = (available-names $d)
        let available = ($names | str join ' ')
        print -e $"ERROR: unknown subcommand: ($name)"
        print -e $"Available: [($available)]"
        exit 1
    }
    if $dry_run {
        print -e ("[dry-run] would record stats for " + $name + " -> " + $r.rel + " in " + (default-stats-file))
    } else {
        try {
            record-hit (default-stats-file) $name $r.rel
        } catch {|e|
            let msg = (err-msg $e)
            print -e $"warning: stats: ($msg)"
        }
    }
    print $r.path
}

def "main check" [--dir: string = ''] {
    let d = (resolve-dir $dir)
    let res = (check-dir $d)
    let head = ("checked " + ($res.files | into string) + " files (" + ($res.errors | into string) + " errors, " + ($res.warnings | into string) + " warnings)")
    mut lines = [$head]
    for i in $res.issues {
        $lines = ($lines | append $"  ($i.severity): ($i.path): ($i.message)")
    }
    print ($lines | str join "\n")
    if $res.errors > 0 {
        print -e ("check failed with " + ($res.errors | into string) + " error(s)")
        exit 1
    }
    print 'ok'
}

def "main graph" [--dir: string = ''] {
    let d = (resolve-dir $dir)
    let res = (build-graph $d)
    for s in $res.skipped {
        print -e $"warning: ($s)"
    }
    print ($res.graph | to json --indent 2)
}

def "main list" [--dir: string = ''] {
    let d = (resolve-dir $dir)
    let rows = (list-prompts $d)
    for r in $rows {
        let internal = if $r.internal { 'internal' } else { '' }
        let pipeline = ($r.pipeline | str join ',')
        print $"($r.name)\t($r.role)\t($internal)\t($r.desc)\t($pipeline)"
    }
}

def "main stats" [--dir: string = '', --stats: string = '', --json, --prune, --dry-run] {
    let stats_path = if ($stats | is-empty) { default-stats-file } else { $stats }
    let entries0 = (load-stats $stats_path)
    mut entries = $entries0
    if $prune {
        if ($dir | is-empty) {
            fail 'references dir is required (--dir)'
        }
        let d = (resolve-dir $dir)
        let res = (prune-ghosts $entries $d)
        $entries = $res.kept
        let n = ($res.removed | length)
        if $dry_run {
            print -e ("[dry-run] would save stats to " + (expand-home $stats_path))
            print -e ("[dry-run] would prune " + ($n | into string) + " ghost entries (target md missing)")
        } else {
            save-stats $stats_path $entries
            print -e ("pruned " + ($n | into string) + " ghost entries (target md missing)")
        }
    }
    let rankings = (rank-stats $entries 0)
    if $json {
        print ($rankings | to json)
    } else {
        print -n (stats-text $rankings)
    }
}
