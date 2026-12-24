#!/usr/bin/env nu

# 求值使用 flake-locked nixpkgs（flake.inputs.nixpkgs.lib），不依赖 NIX_PATH，
# 避免 <nixpkgs> channel 与 flake.lock 漂移。

use ../../.nu/mod.nu [fail find-repo-root load-fleet run-capture run-checked]

def sorted-json []: record -> string {
    let raw = ($in | to json)
    let result = (run-capture ['jq' '-S' '.'] --stdin $raw)
    if $result.exit_code != 0 {
        fail $'jq failed to sort JSON: ($result.stderr | str trim)'
    }
    $result.stdout | str trim
}

def main [] {
    print 'usage: nu hosts.nu <list|show <node>|json|peers>'
}

def "main list" []: nothing -> nothing {
    let fleet = (load-fleet (find-repo-root))
    $fleet.nodes | columns | sort | each {|name| print $name } | ignore
}

def "main show" [node: string]: nothing -> string {
    let fleet = (load-fleet (find-repo-root))
    let names = ($fleet.nodes | columns)
    if not ($node in $names) {
        fail $'unknown node: ($node) (known: ($names | sort | str join ", "))'
    }
    $fleet.nodes | get -o $node | sorted-json
}

def "main json" []: nothing -> string {
    let fleet = (load-fleet (find-repo-root))
    {
        schemaVersion: 1
        nodes: $fleet.nodes
        deployRoutes: $fleet.deployRoutes
        singboxServers: $fleet.singboxServers
        nezha: $fleet.nezha
        knownDevices: $fleet.knownDevices
        checks: $fleet.checks
    } | sorted-json
}

def declared-device-names [fleet: record]: nothing -> list<string> {
    $fleet.nodes
    | transpose name node
    | each {|row| ($row.node | get -o tailscale | default {} | get -o hostname | default $row.name) }
    | sort
}

def peer-state []: nothing -> list<record> {
    let result = (run-checked ['tailscale' 'status' '--json'])
    let status_json = (try {
        $result.stdout | from json
    } catch {|err|
        fail $'failed to parse tailscale status JSON: ($err.msg)'
    })
    $status_json
    | get -o Peer
    | default {}
    | values
    | each {|peer|
        {
            device: ($peer.DNSName | split row '.' | first)
            online: ($peer | get -o Online | default false)
            lastSeen: ($peer | get -o LastSeen | default null)
        }
    }
    | sort-by device
}

def reconcile-peers [fleet: record, peers: list<record>]: nothing -> record {
    let declared = (declared-device-names $fleet)
    let known = ($fleet.knownDevices | each {|device| $device.name } | sort)
    let undeclared = (
        $peers | where {|peer| not (($peer.device in $declared) or ($peer.device in $known)) }
    )
    {
        declared: $declared
        known: $known
        peers: $peers
        undeclared: $undeclared
    }
}

def "main peers" []: nothing -> string {
    let fleet = (load-fleet (find-repo-root))
    reconcile-peers $fleet (peer-state) | sorted-json
}
