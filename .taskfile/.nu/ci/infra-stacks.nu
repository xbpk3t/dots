#!/usr/bin/env nu

# List `layer-infra` Terramate stacks as a compact JSON array for CI matrices.
#
#   nu .taskfile/.nu/ci/infra-stacks.nu [--stack all|infra/stacks/...]

use ../base/mod.nu *

# Keep all stacks, or only the exact STACK path.
export def select-stacks [all: list<string>, stack: string]: nothing -> list<string> {
    if ($stack | is-empty) or ($stack == 'all') {
        $all
    } else {
        $all | where {|s| $s == $stack }
    }
}

def main [
    --stack: string = 'all'
]: nothing -> nothing {
    let res = (run-checked ['terramate' 'list' '--tags' 'layer-infra'])
    let all = (
        $res.stdout
        | lines
        | each {|line| $line | str trim }
        | where {|line| $line | is-not-empty }
    )
    let selected = (select-stacks $all $stack)
    if ($selected | is-empty) {
        if ($all | is-empty) {
            fail "'terramate list --tags layer-infra' returned no stacks"
        }
        fail $"'($stack)' is not in 'terramate list --tags layer-infra'"
    }
    print ($selected | to json --raw | str trim)
}
