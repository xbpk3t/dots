#!/usr/bin/env nu

use ../../.nu/mod.nu [
    assert-under
    fail
    print-command
    print-plan
    run-capture
    run-checked
    shjoin
]

const SNAPSHOT_FILE = 'test_untracked.txt'
const BACKGROUND_LIMIT = 7800
const BACKGROUND_HEADER = "\n\n# Unpushed change intent\n\n"

def repo-root []: nothing -> string {
    let res = (run-capture ['git' 'rev-parse' '--show-toplevel'])
    if $res.exit_code != 0 {
        fail $'not in a git repository: ($res.stderr | str trim)'
    }
    $res.stdout | str trim | path expand
}

def resolve-artifacts-dir [dir: string]: nothing -> string {
    if ($dir | is-empty) {
        fail '--artifacts-dir is required'
    }
    let resolved = ($dir | path expand)
    if ($resolved | path exists) and (($resolved | path type) != 'dir') {
        fail $'artifacts dir is not a directory: ($resolved)'
    }
    $resolved
}

def ensure-artifacts-dir [dir: string]: nothing -> nothing {
    if not ($dir | path exists) {
        mkdir $dir
    }
}

def git-capture [root: string, args: list<string>]: nothing -> record {
    run-capture (['git'] | append $args) --cwd $root
}

def git-checked [root: string, args: list<string>]: nothing -> record {
    run-checked (['git'] | append $args) --cwd $root
}

def assert-clean-tree [root: string]: nothing -> nothing {
    let status = (git-capture $root ['status' '--porcelain'])
    if $status.exit_code != 0 {
        fail $'git status failed: ($status.stderr | str trim)'
    }
    if not (($status.stdout | str trim) | is-empty) {
        let short = (git-capture $root ['status' '--short'])
        fail $'pre-pr-review: working tree is not clean; commit or stash first\n($short.stdout | str trim)'
    }
}

def resolve-base-ref [root: string, explicit: string]: nothing -> string {
    if not ($explicit | is-empty) {
        let check = (git-capture $root ['rev-parse' '--verify' '-q' $"($explicit)^{commit}"])
        if $check.exit_code != 0 {
            fail $'pre-pr-review: invalid base ref: ($explicit)'
        }
        $explicit
    } else {
        let upstream = (git-capture $root ['rev-parse' '--abbrev-ref' '--symbolic-full-name' '@{u}'])
        let upstream_name = ($upstream.stdout | str trim)
        if $upstream.exit_code == 0 and not ($upstream_name | is-empty) {
            $upstream_name
        } else {
            let origin_main = (git-capture $root ['rev-parse' '--verify' '-q' 'origin/main'])
            if $origin_main.exit_code == 0 { 'origin/main' } else { 'main' }
        }
    }
}

def list-untracked [root: string]: nothing -> list<string> {
    let res = (git-capture $root ['ls-files' '-z' '--others' '--exclude-standard'])
    if $res.exit_code != 0 {
        fail $'git ls-files failed: ($res.stderr | str trim)'
    }
    let text = ($res.stdout | str replace --all (char nul) "\n" | str trim)
    if ($text | is-empty) { [] } else { $text | lines | sort }
}

def resolve-removable [root: string, file: string]: nothing -> string {
    if ($file | is-empty) {
        fail 'empty path in untracked snapshot'
    }
    let base = ($root | path expand)
    let full = (($base | path join $file) | path expand)
    let checked = (assert-under $base $full)
    if $checked == $base {
        fail $'refusing to remove repository root: ($full)'
    }
    $checked
}

def remove-untracked [root: string, files: list<string>]: nothing -> nothing {
    for file in $files {
        let full = (resolve-removable $root $file)
        if ($full | path exists) {
            rm --recursive --force $full
        }
    }
}

def build-background [root: string, artifacts_dir: string]: nothing -> string {
    let agents = ($root | path join 'AGENTS.md')
    let dots = ($root | path join '.apm' 'instructions' 'dots.instructions.md')
    let instructions_path = if ($agents | path exists) {
        $agents
    } else if ($dots | path exists) {
        $dots
    } else {
        ''
    }
    let instructions = if ($instructions_path | is-empty) { '' } else { open --raw $instructions_path }
    let intent_path = ($artifacts_dir | path join 'intent.md')
    let intent = if ($intent_path | path exists) { open --raw $intent_path } else { '' }
    let header_len = ($BACKGROUND_HEADER | str length --grapheme-clusters)
    let base_len = ($instructions | str length --grapheme-clusters)
    let budget = $BACKGROUND_LIMIT - $base_len - $header_len
    if $budget < 0 {
        $instructions | str substring --grapheme-clusters 0..<$BACKGROUND_LIMIT
    } else {
        let trimmed = ($intent | str substring --grapheme-clusters 0..<$budget)
        if ($trimmed | is-empty) {
            $instructions
        } else {
            $instructions + $BACKGROUND_HEADER + $trimmed
        }
    }
}

def "main prep" [
    --artifacts-dir: string
    --base-ref: string = ''
    --dry-run
]: nothing -> nothing {
    let root = (repo-root)
    let artifacts = (resolve-artifacts-dir $artifacts_dir)
    assert-clean-tree $root
    let base = (resolve-base-ref $root $base_ref)
    let count_res = (git-capture $root ['rev-list' '--count' $"($base)..HEAD"])
    if $count_res.exit_code != 0 {
        fail $'git rev-list failed: ($count_res.stderr | str trim)'
    }
    let count = ($count_res.stdout | str trim)
    if $count == '0' {
        fail $'pre-pr-review: no unpushed commits against ($base)'
    }

    if $dry_run {
        print-plan 'pre-pr prep' {
            base_ref: $base
            artifacts_dir: $artifacts
            commits: $count
        } --commands [
            (shjoin ['git' 'log' '--format=%h %s%n%b' $"($base)..HEAD"])
            (shjoin ['git' 'diff' $"($base)...HEAD"])
            $"write ($artifacts)/base_ref, intent.md, diff.patch, background.md"
        ]
        return
    }

    ensure-artifacts-dir $artifacts
    let intent = (git-checked $root ['log' '--format=%h %s%n%b' $"($base)..HEAD"])
    let diff = (git-checked $root ['diff' $"($base)...HEAD"])
    ($base + "\n") | save --force ($artifacts | path join 'base_ref')
    $intent.stdout | save --force ($artifacts | path join 'intent.md')
    $diff.stdout | save --force ($artifacts | path join 'diff.patch')
    let background = (build-background $root $artifacts)
    $background | save --force ($artifacts | path join 'background.md')
    print $base
}

def "main ocr" [
    --artifacts-dir: string
    --model: string = ''
    --dry-run
]: nothing -> nothing {
    let root = (repo-root)
    let artifacts = (resolve-artifacts-dir $artifacts_dir)
    let base_ref_path = ($artifacts | path join 'base_ref')
    if not ($base_ref_path | path exists) {
        fail $'missing base_ref artifact: ($base_ref_path)'
    }
    let background = ($artifacts | path join 'background.md')
    if not ($background | path exists) {
        fail $'missing background artifact: ($background)'
    }
    let base = (open --raw $base_ref_path | str trim)
    let output = ($artifacts | path join 'ocr.json')
    let base_argv = [
        'ocr' 'review' '--from' $base '--to' 'HEAD' '--format' 'json' '--audience' 'agent'
        '--background-file' $background '--output' $output
    ]
    let argv = if ($model | is-empty) { $base_argv } else { $base_argv | append ['--model' $model] }
    if $dry_run {
        print-command $argv
        return
    }
    let res = (run-checked $argv --cwd $root)
    if not ($res.stdout | is-empty) { print -n $res.stdout }
    if not ($res.stderr | is-empty) { print -e -n $res.stderr }
}

def "main test" [
    --artifacts-dir: string
    --test-command: any = ''
    --dry-run
]: nothing -> nothing {
    let root = (repo-root)
    let artifacts = (resolve-artifacts-dir $artifacts_dir)
    let test_command = ($test_command | into string)
    let use_custom = (not ($test_command | is-empty))

    if $dry_run {
        let commands = if $use_custom {
            [ (shjoin ['sh' '-c' $test_command]) ]
        } else {
            ['task pc', 'task pc (retry if first fails)', 'task nix:test']
        }
        print-plan 'pre-pr test' {
            artifacts_dir: $artifacts
            test_command: $test_command
        } --commands $commands
        return
    }

    let before = (list-untracked $root)
    let result = if $use_custom {
        # TEST_COMMAND is an explicit operator override from the workflow input.
        run-capture ['sh' '-c' $test_command] --cwd $root
    } else {
        let first = (run-capture ['task' 'pc'] --cwd $root)
        let pc = if $first.exit_code == 0 { $first } else { run-capture ['task' 'pc'] --cwd $root }
        if $pc.exit_code == 0 {
            run-capture ['task' 'nix:test'] --cwd $root
        } else {
            $pc
        }
    }
    if not ($result.stdout | is-empty) { print -n $result.stdout }
    if not ($result.stderr | is-empty) { print -e -n $result.stderr }

    let after = (list-untracked $root)
    let new_files = ($after | where {|file| $file not-in $before })
    let snapshot = ($artifacts | path join $SNAPSHOT_FILE)
    let text = if ($new_files | is-empty) { '' } else { ($new_files | str join "\n") + "\n" }
    $text | save --force $snapshot

    if $result.exit_code != 0 {
        remove-untracked $root $new_files
        exit $result.exit_code
    }
}

def "main commit" [
    --artifacts-dir: string
    --dry-run
]: nothing -> nothing {
    let root = (repo-root)
    let artifacts = (resolve-artifacts-dir $artifacts_dir)
    let snapshot = ($artifacts | path join $SNAPSHOT_FILE)
    let generated = if ($snapshot | path exists) {
        let text = (open --raw $snapshot | str trim)
        if ($text | is-empty) { [] } else { $text | lines | where {|line| not ($line | is-empty) } }
    } else {
        []
    }
    let upstream = (git-capture $root ['rev-parse' '--abbrev-ref' '--symbolic-full-name' '@{u}'])
    let has_upstream = ($upstream.exit_code == 0)
    let push_args = if $has_upstream { ['push'] } else { ['push' '-u' 'origin' 'HEAD'] }

    if $dry_run {
        let cleanup = ($generated | each {|file| shjoin ['rm' '-r' '-f' (resolve-removable $root $file)] })
        let status = (git-capture $root ['status' '--porcelain'])
        let dirty = not (($status.stdout | str trim) | is-empty)
        let commands = if $dirty {
            [
                'git add -A'
                'git commit -m "chore(review): apply ocr+simplify fixes"'
                (shjoin (['git'] | append $push_args))
            ]
        } else {
            [ (shjoin (['git'] | append $push_args)) ]
        }
        print-plan 'pre-pr commit' {
            artifacts_dir: $artifacts
            dirty: $dirty
        } --commands $commands --cleanup $cleanup
        return
    }

    if ($generated | length) > 0 {
        print -e 'pre-pr-review: removing untracked files generated by tests:'
        for file in $generated {
            print -e $'  ($file)'
        }
        remove-untracked $root $generated
    }

    let status = (git-capture $root ['status' '--porcelain'])
    if $status.exit_code != 0 {
        fail $'git status failed: ($status.stderr | str trim)'
    }
    let dirty = not (($status.stdout | str trim) | is-empty)
    if $dirty {
        let short = (git-checked $root ['status' '--short'])
        if not ($short.stdout | is-empty) { print -n $short.stdout }
        git-checked $root ['add' '-A'] | ignore
        git-checked $root ['commit' '-m' 'chore(review): apply ocr+simplify fixes'] | ignore
    }
    git-checked $root $push_args | ignore
    let head = (git-checked $root ['rev-parse' 'HEAD'])
    let git_dir = (git-checked $root ['rev-parse' '--absolute-git-dir'])
    (($head.stdout | str trim) + "\n") | save --force (($git_dir.stdout | str trim) | path join 'reviewed-head')
}

def main [] {
    print 'Usage: pre-pr.nu <prep|ocr|test|commit> --artifacts-dir <dir> [--base-ref <ref>] [--model <model>] [--test-command <cmd>] [--dry-run]'
}
