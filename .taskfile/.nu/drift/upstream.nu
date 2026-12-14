use ../base/mod.nu *
use ../nix/eval.nu [nix-eval-raw]

# track -> flake input / 源码子目录。
const TRACK_INPUT = {
    hm: "home-manager"
    nixos: "nixpkgs"
    darwin: "darwin"
}
const TRACK_SUBDIR = {
    hm: "modules"
    nixos: "nixos/modules"
    darwin: "modules"
}

# 取上游 input 的 store path。A 类只关心“当前 lock 下的上游”，不看 latest。
export def input-path [root: path, track: string]: nothing -> string {
    let input = ($TRACK_INPUT | get -o $track)
    if $input == null {
        fail $"unknown track: ($track)"
    }
    let expr = 'let f = builtins.getFlake (toString ./.); in f.inputs.' + $input + '.outPath'
    nix-eval-raw $expr --expression --cwd $root
}

# 在指定源码目录里跑 rg，返回 file/line/text。
# rg 退出码 1 = 没匹配，不是错误。
export def scan-source [root: path, pattern: string]: nothing -> list<record> {
    let res = (run-capture [
        'rg'
        '-n'
        '--no-heading'
        '--color'
        'never'
        '--glob'
        '*.nix'
        '-e'
        $pattern
        ($root | into string)
    ])
    if not ($res.exit_code in [0 1]) {
        fail $"rg failed \(exit ($res.exit_code)): ($res.stderr | str trim)"
    }
    $res.stdout
    | lines
    | where {|line| $line | is-not-empty }
    | parse -r '^(?<file>[^:]+):(?<line>\d+):(?:(?<column>\d+):)?(?<text>.*)$'
}

# unit / 文件名 -> 上游 subject。只覆盖已知别名；未知的保留原名。
export def subject-of [name: string]: nothing -> string {
    let exact = {
        "restic-backup": "restic"
        "dagu-scheduler": "dagu"
        "dagu-web": "dagu"
        "mihomo-tun": "mihomo"
        "nezha-agent": "nezha"
        "wslg-wayland-link": "wslg"
    }
    $exact
    | get -o $name
    | default ($name | str replace -r '-(scheduler|web|agent|tun|backup|wayland-link)$' '')
}

# 覆盖分类。option 存在只说明“有模块”，不说明“生成了你的 unit/文件”。
export def classify [
    entry: record
    option_hits: list<record>
    unit_hits: list<record>
]: nothing -> string {
    if $entry.status == "extend" {
        return "extend"
    }
    if $entry.kind == "service" and ($unit_hits | is-not-empty) {
        return "full"
    }
    if ($option_hits | is-not-empty) {
        return "partial"
    }
    "none"
}

# option 命中里排除 news 文件：报告要指向真正的 option/module 定义。
export def definition-hits [src: path, subject: string]: nothing -> list<record> {
    let subject = ($subject | str escape-regex)
    scan-source $src ('programs\.' + $subject + '|services\.' + $subject)
    | where {|hit| not ($hit.file | str contains "/modules/misc/news/") }
}

# unit 名要精确匹配，避免 `restic-backup` 命中 `restic-backups-${name}`。
export def unit-pattern [unit: string]: nothing -> string {
    let unit = ($unit | str escape-regex)
    'systemd\.(user\.)?services\."' + $unit + '"(\.|\s|=)|systemd\.(user\.)?services\.' + $unit + '(\.|\s|=)|launchd\.(agents|daemons)\.' + $unit + '(\.|\s|=)|nameValuePair "' + $unit + '"|serviceName = "' + $unit + '"'
}

# A 类 findings：inventory × 上游源码。
export def a-findings [root: path, inventory: record]: nothing -> list<record> {
    let tracks = (
        $inventory
        | values
        | each {|entry| $entry | get -o track | default null }
        | compact
        | where {|track| $track in ["hm" "nixos" "darwin"] }
        | uniq
    )
    let sources = (
        $tracks
        | reduce --fold {} {|track, acc| $acc | insert $track (input-path $root $track) }
    )

    $inventory
    | transpose id entry
    | where {|row| $row.entry.kind in ['service' 'config-file'] }
    | each {|row|
        let entry = $row.entry
        let track = $entry.track
        if not ($track in ['hm' 'nixos' 'darwin']) {
            return null
        }

        let source_path = ($sources | get -o $track)
        if $source_path == null {
            return null
        }
        let src = ($source_path | path join ($TRACK_SUBDIR | get $track))
        let subject = $entry.subject
        let option_hits = (definition-hits $src $subject)
        let units = ($entry | get -o units | default [])
        # extend 已经确认是上游模块的 override；再按 subject 扫 unit 只会把
        # `services.<subject>` 当成 unit 证据，产生重复噪声。
        let unit_hits = (
            if $entry.status == "extend" {
                []
            } else {
                $units
                | each {|unit| scan-source $src (unit-pattern $unit) }
                | flatten
            }
        )
        let coverage = (classify $entry $option_hits $unit_hits)
        let detail = (
            if $coverage == "full" {
                "上游 module 生成同名 unit"
            } else if $coverage == "partial" {
                "上游 option 存在；本地能力未被完全覆盖"
            } else if $coverage == "extend" {
                "上游 module 已启用；本地是 override"
            } else {
                "未找到上游 option/unit"
            }
        )

        {
            id: $"a:($row.id)"
            category: "A"
            subject: $subject
            track: $track
            source: $entry.source
            status: $entry.status
            coverage: $coverage
            detail: $detail
            evidence: {
                option: ($option_hits | first 3)
                unit: ($unit_hits | first 3)
            }
        }
    }
    | compact
}
