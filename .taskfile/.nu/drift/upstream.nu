use ../base/mod.nu *
use ../nix/eval.nu [nix-eval-json]

# track -> 上游源码子目录。
const TRACK_SUBDIR = {
    hm: "modules"
    nixos: "nixos/modules"
    darwin: "modules"
}

# 取所有 track 的上游 input store path。A 类只关心“当前 lock 下的上游”，不看 latest。
# 一次 eval 取全量，避免每个 track 起一个 nix 进程。
export def input-paths [root: path]: nothing -> record {
    let expr = 'let f = builtins.getFlake (toString ./.); in {
      hm = f.inputs.home-manager.outPath;
      nixos = f.inputs.nixpkgs.outPath;
      darwin = f.inputs.darwin.outPath;
    }'
    nix-eval-json $expr --expression --cwd $root
}

# 在指定源码目录里跑 rg，返回 file/line/text。
# rg 退出码 1 = 没匹配，不是错误。
export def scan-source [root: path, pattern: string]: nothing -> list<record> {
    let res = (run-capture [
        'rg'
        '-n'
        '--with-filename'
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

# 覆盖分类。option 存在只说明“有模块”，不说明“生成了你的 unit/文件”。
export def classify [
    entry: record
    option_hits: list<record>
    unit_hits: list<record>
    file_hits: list<record>
]: nothing -> string {
    if $entry.status == "extend" {
        return "extend"
    }
    if $entry.kind == "config-file" and ($file_hits | is-not-empty) {
        return "full"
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
    let sources = (input-paths $root)

    $inventory
    | transpose id entry
    | where {|row| $row.entry.kind in ['service' 'config-file'] }
    | each {|row|
        let entry = $row.entry
        let track = $entry.track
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
        let paths = ($entry | get -o paths | default {} | values)
        let option_files = ($option_hits | each {|hit| $hit.file } | uniq)
        let file_hits = (
            $option_files
            | each {|file|
                $paths
                | each {|path|
                    let base = ($path | path basename | str escape-regex)
                    scan-source $file ('(home\.file|xdg\.configFile|configFile|settings).*' + $base)
                }
            }
            | flatten
            | flatten
        )
        let coverage = (classify $entry $option_hits $unit_hits $file_hits)
        let detail = (
            if $coverage == "full" {
                if $entry.kind == "config-file" {
                    "上游 module 生成同名配置文件"
                } else {
                    "上游 module 生成同名 unit"
                }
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
                file: ($file_hits | first 3)
            }
        }
    }
    | compact
}
