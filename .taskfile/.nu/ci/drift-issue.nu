#!/usr/bin/env nu

# Update the rolling `config-drift` issue from the rendered drift report.
#
#   nu .taskfile/.nu/ci/drift-issue.nu --report .drift/drift.md
#
# --dry-run executes read-only gh queries and prints mutating commands.

use ../base/mod.nu *
use ./gh.nu *

const LABEL = 'config-drift'
const LABEL_COLOR = '1D76DB'
const LABEL_DESCRIPTION = 'config drift audit'
const TITLE = 'config drift report'

# Extract the first reportHash marker from the rendered Markdown.
export def report-hash [markdown: string]: nothing -> string {
    let matches = ($markdown | parse -r '<!-- reportHash: (?<hash>[0-9a-f]+) -->')
    if ($matches | is-empty) {
        fail 'drift report is missing <!-- reportHash: ... -->'
    }
    $matches | first | get hash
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

def main [
    --report: path = '.drift/drift.md'
    --dry-run
]: nothing -> nothing {
    let config = (get-gh-config)
    let report_path = ($report | path expand)
    if not ($report_path | path exists) {
        fail $'drift report not found: ($report_path)'
    }
    let md = (try {
        open --raw $report_path
    } catch {|err|
        fail $'failed to read drift report ($report_path): ($err.msg)'
    })
    let hash = (report-hash $md)

    ensure-label $config --dry-run=$dry_run

    let issues = (
        gh-json [
            'issue' 'list' '--label' $LABEL '--state' 'open'
            '--limit' '1' '--json' 'number'
        ] --config $config
    )
    if ($issues == null) or ($issues | is-empty) {
        let args = [
            'issue' 'create' '--title' $TITLE
            '--body-file' ($report_path | into string)
            '--label' $LABEL
        ]
        let args = (if ($config.assignee | is-not-empty) { $args ++ ['--assignee' $config.assignee] } else { $args })
        run-gh $args --config $config --dry-run=$dry_run | ignore
        return
    }

    let issue_number = ($issues | first | get number)
    let view = (gh-json ['issue' 'view' ($issue_number | into string) '--json' 'body'] --config $config)
    let body = (if $view == null { '' } else { $view | get -o body | default '' })
    if ($body | str contains $hash) {
        print 'reportHash unchanged; no update'
        return
    }

    run-gh ['issue' 'comment' ($issue_number | into string) '--body-file' ($report_path | into string)] --config $config --dry-run=$dry_run | ignore
    run-gh ['issue' 'edit' ($issue_number | into string) '--body-file' ($report_path | into string)] --config $config --dry-run=$dry_run | ignore
}
