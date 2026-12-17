#!/usr/bin/env nu

# Reconcile the rolling `flake-lock` issue with the update-flake-lock PR state.
#
#   nu .taskfile/.nu/ci/flake-lock-issues.nu reconcile
#   nu .taskfile/.nu/ci/flake-lock-issues.nu close-all --comment "..."
#
# --dry-run executes read-only gh queries and prints mutating commands.

use ../base/mod.nu *
use ./gh.nu *

const LABEL = 'flake-lock'
const LABEL_COLOR = 'FBCA04'
const LABEL_DESCRIPTION = 'flake.lock 自动更新失败'
const BRANCH = 'update_flake_lock_action'
const OK_STATES = ['SUCCESS' 'SKIPPED' 'NEUTRAL']
const PENDING_STATES = ['PENDING' 'QUEUED' 'IN_PROGRESS' 'WAITING' 'EXPECTED']
const CLOSED_COMMENT = 'flake.lock 更新已落地/已恢复，自动关闭。'

# Classify `gh pr checks --json` rows into failures and pending count.
export def classify-checks [checks: list<record>]: nothing -> record {
    let failures = (
        $checks
        | where {|c| ($c.state not-in $OK_STATES) and ($c.state not-in $PENDING_STATES) }
    )
    let pending = ($checks | where {|c| $c.state in $PENDING_STATES } | length)
    { failures: $failures, pending: $pending }
}

# Render the issue body for a failed bot PR.
export def render-failure-body [pr_number: int, failures: list<record>]: nothing -> string {
    let items = (
        $failures
        | each {|c| '- ' + $c.name + ': ' + $c.state + ' (' + $c.link + ')' }
        | str join (char newline)
    )
    [
        ('bot PR #' + ($pr_number | into string) + ' 的 required checks 失败：')
        ''
        $items
        ''
        '处理方式：上游恢复/修好 main 后，下一次每周六的定时运行会自动重试并合并；不需要手动关闭 PR。'
        ''
    ] | str join (char newline)
}

def issue-numbers [config: record, limit: int]: nothing -> list<int> {
    let issues = (
        gh-json [
            'issue' 'list' '--label' $LABEL '--state' 'open'
            '--limit' ($limit | into string) '--json' 'number'
        ] --config $config
    )
    if ($issues == null) or ($issues | is-empty) {
        []
    } else {
        $issues | get number
    }
}

def ensure-label [config: record, --dry-run]: nothing -> nothing {
    let argv = ['gh' 'label' 'create' $LABEL '--color' $LABEL_COLOR '--description' $LABEL_DESCRIPTION]
    if $dry_run {
        print $'would run: (shjoin $argv)'
        return
    }
    # Label may already exist; ignore failure just like `|| true`.
    run-capture $argv --extra-env $config.extra_env | ignore
}

def close-all [config: record, comment: string, --dry-run]: nothing -> nothing {
    for number in (issue-numbers $config 20) {
        run-gh ['issue' 'close' ($number | into string) '--comment' $comment] --config $config --dry-run=$dry_run | ignore
    }
}

def "main close-all" [
    --comment: string = 'flake.lock 已无需更新，自动关闭。'
    --dry-run
]: nothing -> nothing {
    let config = (get-gh-config)
    close-all $config $comment --dry-run=$dry_run
}

def "main reconcile" [
    --dry-run
]: nothing -> nothing {
    let config = (get-gh-config)
    ensure-label $config --dry-run=$dry_run

    let prs = (
        gh-json [
            'pr' 'list' '--head' $BRANCH '--state' 'open'
            '--limit' '1' '--json' 'number'
        ] --config $config
    )
    let pr_number = (if ($prs == null) or ($prs | is-empty) { null } else { $prs | first | get number })
    if $pr_number == null {
        close-all $config $CLOSED_COMMENT --dry-run=$dry_run
        return
    }

    # `gh pr checks` exits non-zero on failures/pending; parse stdout regardless.
    let res = (capture-gh ['pr' 'checks' ($pr_number | into string) '--json' 'name,state,link'] --config $config)
    let raw = ($res.stdout | str trim)
    let checks = (
        if ($raw | is-empty) {
            []
        } else {
            try {
                $raw | from json
            } catch {|err|
                fail $'invalid JSON from gh pr checks: ($err.msg)'
            }
        }
    )
    if ($checks | length) == 0 {
        print 'no checks reported yet; leave issue state unchanged'
        return
    }

    let classified = (classify-checks $checks)
    if ($classified.failures | is-not-empty) {
        let body = (render-failure-body $pr_number $classified.failures)
        let issues = (
            gh-json [
                'issue' 'list' '--label' $LABEL '--state' 'open'
                '--limit' '1' '--json' 'number'
            ] --config $config
        )
        if ($issues == null) or ($issues | is-empty) {
            let args = [
                'issue' 'create'
                '--title' $'flake.lock update 失败（PR #($pr_number)）'
                '--body' $body
                '--label' $LABEL
            ]
            let args = (if ($config.assignee | is-not-empty) { $args ++ ['--assignee' $config.assignee] } else { $args })
            run-gh $args --config $config --dry-run=$dry_run | ignore
        } else {
            let issue_number = ($issues | first | get number)
            run-gh ['issue' 'comment' ($issue_number | into string) '--body' $body] --config $config --dry-run=$dry_run | ignore
        }
        return
    }

    if $classified.pending > 0 {
        print 'checks still pending; leave issue state unchanged'
        return
    }
    close-all $config $CLOSED_COMMENT --dry-run=$dry_run
}

def main []: nothing -> nothing {
    print 'usage: nu flake-lock-issues.nu <reconcile|close-all> [--comment ...] [--dry-run]'
}
