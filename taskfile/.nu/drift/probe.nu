use ../base/mod.nu *
use ./config.nu [config-text]

# D2：跑 app 自己的命令，断言声明出来的配置真的被读到。
# CI 只跑 where = "ci"；where = "host" 标 skipped，交给 host-local runner。
export def probe-findings [
    root: path
    inventory: record
    --where: string = "ci"
]: nothing -> list<record> {
    let has_timeout = (not (which timeout | is-empty))

    $inventory
    | transpose id entry
    | where {|row| ($row.entry | get -o probe) != null }
    | each {|row|
        let entry = $row.entry
        let probe = $entry.probe
        let base = {
            id: $"d2:($row.id)"
            category: "D"
            subject: $entry.subject
            track: $entry.track
            source: $entry.source
            coverage: "effective-config"
        }

        if $probe.where != $where {
            return ($base | merge {
                status: "skipped"
                evidence: {
                    where: $probe.where
                    cmd: $probe.cmd
                }
            })
        }

        let command = ($probe.cmd | first)
        if (which $command | is-empty) {
            return ($base | merge {
                status: "unknown"
                detail: $"command not found: ($command)"
                evidence: {
                    error: "command-not-found"
                    cmd: $probe.cmd
                }
            })
        }

        let platform = (
            if $where == "ci" {
                "linux"
            } else if $nu.os-info.name == "macos" {
                "darwin"
            } else {
                "linux"
            }
        )
        let relative = (
            $entry
            | get -o paths
            | default {}
            | get -o $platform
        )
        let config = (config-text $root $entry)
        if $relative != null and (not $config.ok) {
            return ($base | merge {
                status: "unknown"
                detail: $"config source: ($config.error)"
                evidence: {
                    error: "config-missing"
                    cmd: $probe.cmd
                }
            })
        }

        let result = (
            with-temp-dir {|dir|
                let home = ($dir | path join "home")
                let xdg = ($dir | path join "xdg")
                mkdir $home
                mkdir $xdg

                if $relative != null {
                    let dest = ($xdg | path join $relative)
                    mkdir ($dest | path dirname)
                    $config.text | save --force $dest
                }

                let argv = (
                    if $has_timeout {
                        (['timeout' '30'] | append $probe.cmd)
                    } else {
                        $probe.cmd
                    }
                )
                run-capture $argv --extra-env {
                    HOME: ($home | into string)
                    XDG_CONFIG_HOME: ($xdg | into string)
                    PNPM_HOME: (($home | path join ".local/share/pnpm") | into string)
                }
            }
        )

        let observed = ($result.stdout | str trim)
        let status = (
            if $result.exit_code in [124 137 143] {
                "unknown"
            } else if $result.exit_code != 0 {
                "fail"
            } else if $observed == $probe.expect {
                "pass"
            } else {
                "fail"
            }
        )
        let detail = (
            if $status == "unknown" {
                if $has_timeout { "probe timed out" } else { "probe failed (timeout unavailable)" }
            } else {
                $"expected ($probe.expect), observed ($observed)"
            }
        )

        $base
        | merge {
            status: $status
            detail: $detail
            evidence: {
                cmd: $probe.cmd
                expect: $probe.expect
                observed: $observed
                exit_code: $result.exit_code
            }
        }
    }
}
