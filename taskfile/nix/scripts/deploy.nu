#!/usr/bin/env nu

use ../../.nu/mod.nu [
    assert-under
    fail
    find-repo-root
    load-deploy-routes
    print-command
    require-command
    run-checked
    split-csv
    split-space
]

def get-deploy-context []: nothing -> record {
    let repo_root = (find-repo-root)
    {
        repo_root: $repo_root
        routes: (load-deploy-routes $repo_root)
    }
}

def route-names [routes: record]: nothing -> list<string> {
    $routes
    | transpose name route
    | where {|row| $row.route.driver == 'ansible-hm'}
    | get name
    | sort
}

def split-nodes [raw: string]: nothing -> list<string> {
    split-csv $raw
}

def select-nodes [available: list<string>, header: string]: nothing -> list<string> {
    let selected = (
        $available
        | str join (char newline)
        | ^gum choose --no-limit --header $header
    )
    $selected
    | lines
    | each {|node| $node | str trim }
    | where {|node| $node | is-not-empty}
}

def build-inventory [routes: record]: nothing -> list<string> {
    $routes
    | transpose name route
    | where {|row| $row.route.driver == 'ansible-hm'}
    | each {|row|
        let port = if $row.route.port == null { '' } else { $' ansible_port=($row.route.port)' }
        $'($row.name) ansible_host=($row.route.host) ansible_user=($row.route.sshUser)($port)'
    }
}

def inventory-content [...lines: string]: nothing -> string {
    (['[hm]'] | append $lines | str join (char newline)) + (char newline)
}

def remove-temp [generated: bool, path: path]: nothing -> nothing {
    if $generated {
        try {
            rm --force $path
        } catch {|err|
            print -e $'warning: failed to remove temp inventory ($path): ($err.msg)'
        }
    }
}

def resolve-repo-output [root: path, value: path]: nothing -> path {
    let candidate = if ($value | str starts-with '/') or ($value | str starts-with '~') {
        $value | path expand
    } else {
        $root | path join $value | path expand
    }
    assert-under $root $candidate
}

def "main hm" [
    --nodes: string = ''
    --inventory: string = ''
    --tags: string = ''
    --playbook: string = ''
    --extra-args: string = ''
    --interactive
    --dry-run
]: nothing -> nothing {
    if (which ansible-playbook | is-empty) {
        require-command 'ansible-playbook' --hint 'enable modules.works.devops.ansible.enable' | ignore
    }

    let ctx = (get-deploy-context)
    let repo_root = $ctx.repo_root
    let routes = $ctx.routes
    let hm_nodes = (route-names $routes)
    let explicit = (split-nodes $nodes)
    let selected = (
        if ($explicit | is-not-empty) {
            $explicit
        } else if $interactive {
            select-nodes $hm_nodes '选择 hm 节点（可多选）'
        } else {
            $hm_nodes
        }
    )

    if $interactive and ($explicit | is-empty) and ($selected | is-empty) {
        fail 'no hm node selected'
    }

    let missing = ($selected | where {|node| $node not-in $hm_nodes})
    if ($missing | is-not-empty) {
        fail $'not ansible-hm nodes: ($missing | str join ", ")'
    }

    let generated = ($inventory | is-empty)
    let inv = if $generated {
        let path = (^mktemp | str trim)
        let content = (inventory-content ...(build-inventory $routes))
        try {
            $content | save --force --raw $path
        } catch {|err|
            fail $'failed to write inventory ($path): ($err.msg)'
        }
        print '==> generated inventory:'
        print $content
        $path
    } else {
        if not ($inventory | path exists) {
            fail $'inventory not found: ($inventory)'
        }
        $inventory
    }

    let playbook_rel = if ($playbook | is-empty) {
        'hosts/hm/_base/ansible/bootstrap.yml'
    } else {
        $playbook
    }
    let playbook_path = (resolve-repo-output $repo_root $playbook_rel)
    let limit_args = if ($selected | is-empty) { [] } else { ['--limit' ($selected | str join ',')] }
    let tag_args = if ($tags | is-empty) { [] } else { ['--tags' $tags] }
    let extra_args = (split-space $extra_args)
    let args = [
        '-i'
        $inv
        $playbook_path
        ...$limit_args
        ...$tag_args
        ...$extra_args
    ]

    if $dry_run {
        print-command (['ansible-playbook'] ++ $args)
        remove-temp $generated $inv
        return
    }

    try {
        run-checked (['ansible-playbook'] ++ $args) --cwd $repo_root | ignore
    } catch {|err|
        remove-temp $generated $inv
        fail $'ansible-playbook failed: ($err.msg)'
    }

    remove-temp $generated $inv
}

def main []: nothing -> nothing {
    print -e 'Usage: deploy.nu <hm> [flags]'
    exit 2
}
