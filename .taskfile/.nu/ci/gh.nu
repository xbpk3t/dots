# Shared helpers for CI-only GitHub CLI scripts.

use ../base/mod.nu *

# Resolve GitHub CLI context from the environment.
# Workflows set GH_TOKEN / GH_REPO / ASSIGNEE; local runs may rely on `gh auth`.
export def get-gh-config []: nothing -> record {
    let token = ($env | get -o GH_TOKEN | default '')
    let repo = ($env | get -o GH_REPO | default '')
    let assignee = ($env | get -o ASSIGNEE | default '')
    let extra_env = (
        (if ($token | is-not-empty) { { GH_TOKEN: $token } } else { {} })
        | merge (if ($repo | is-not-empty) { { GH_REPO: $repo } } else { {} })
    )
    {
        assignee: $assignee
        extra_env: $extra_env
    }
}

# Run a mutating gh command; --dry-run prints it instead.
export def run-gh [
    args: list<string>
    --config: record
    --dry-run
]: nothing -> record {
    let argv = (['gh'] ++ $args)
    if $dry_run {
        print $'would run: (shjoin $argv)'
        return { exit_code: 0, stdout: '', stderr: '' }
    }
    run-checked $argv --extra-env $config.extra_env
}

# Run a read-only gh command and capture output without failing on non-zero exit.
export def capture-gh [
    args: list<string>
    --config: record
]: nothing -> record {
    run-capture (['gh'] ++ $args) --extra-env $config.extra_env
}

# Run a read-only gh --json command and parse its JSON output.
export def gh-json [
    args: list<string>
    --config: record
]: nothing -> any {
    let res = (capture-gh $args --config $config)
    if $res.exit_code != 0 {
        fail $'gh failed rc=($res.exit_code): ($res.stderr | str trim)'
    }
    let raw = ($res.stdout | str trim)
    if ($raw | is-empty) {
        return null
    }
    try {
        $raw | from json
    } catch {|err|
        fail $'invalid JSON from gh: ($err.msg)'
    }
}
