#!/usr/bin/env nu


use ../../.nu/mod.nu [find-repo-root nix-eval-json run-capture split-csv load-inventory fail]
use ../../.nu/drift/package.nu [package-findings]
use ../../.nu/nix/closure.nu [closure-paths sum-size added-size set-of pick-profile]

const MiB = 1048576

def current-systems []: nothing -> list<string> {
    if $nu.os-info.name == 'macos' { ['aarch64-darwin'] } else { ['x86_64-linux'] }
}

def eval-host-packages [
    request: record<root: path, system: string, host: string, kind: string>
]: nothing -> list {
    let expr = '
    let
      root = builtins.getEnv "SIZE_ROOT";
      system = builtins.getEnv "SIZE_SYSTEM";
      host = builtins.getEnv "SIZE_HOST";
      kind = builtins.getEnv "SIZE_KIND";
      f = builtins.getFlake root;
      lib = f.inputs.nixpkgs.lib;
      cfg =
        if kind == "home"
        then builtins.getAttr host (f.homeConfigurations or { })
        else if system == "x86_64-linux"
        then builtins.getAttr host (f.nixosConfigurations or { })
        else builtins.getAttr host (f.darwinConfigurations or { });
      packages =
        if kind == "home"
        then cfg.config.home.packages or [ ]
        else (lib.concatMap (u: u.home.packages or [ ])
              (lib.attrValues (cfg.config.home-manager.users or { })));
    in
      map (p: { n = p.pname or p.name or "?"; p = p.outPath; }) packages
    '
    with-env {
        SIZE_ROOT: ($request.root | into string)
        SIZE_SYSTEM: $request.system
        SIZE_HOST: $request.host
        SIZE_KIND: $request.kind
    } {
        nix-eval-json $expr --expression --cwd $request.root
    }
}

def eval-host-batch [
    requests: list<record<root: path, system: string, host: string, kind: string>>
]: nothing -> list {
    $requests | each {|request|
        try {
            eval-host-packages $request
        } catch {|err|
            print -e ($'  ERROR  eval ($request.host) 失败：' + ($err.msg | str replace -a "\n" " | "))
            []
        }
    } | flatten
}

def collect-packages [root: path, system: string, host: string]: nothing -> list {
    let expr = '
    let
      root = builtins.getEnv "SIZE_ROOT";
      system = builtins.getEnv "SIZE_SYSTEM";
      host = builtins.getEnv "SIZE_HOST";
      f = builtins.getFlake root;
      lib = f.inputs.nixpkgs.lib;
      pick = a: if host == "" then a else lib.filterAttrs (n: _: n == host) a;
      systems =
        if system == "x86_64-linux"
        then pick (f.nixosConfigurations or { })
        else pick (f.darwinConfigurations or { });
    in
      {
        hosts = builtins.attrNames systems;
        homes = builtins.attrNames (pick (f.homeConfigurations or { }));
      }
    '
    let names = (with-env { SIZE_ROOT: ($root | into string), SIZE_SYSTEM: $system, SIZE_HOST: $host } {
        nix-eval-json $expr --expression --cwd $root
    })
    let requests = (
        ($names.homes | each {|h| { root: $root, system: $system, host: $h, kind: 'home' } })
        | append ($names.hosts | each {|h| { root: $root, system: $system, host: $h, kind: 'system' } })
    )
    eval-host-batch $requests
}

# 单条查询，单条失败不影响其他：批量查询只要有一条不在 cache 里就整批非零。
def query-size [path: string, cache: string]: nothing -> record {
    let cached = (run-capture ['nix' 'path-info' '--store' $cache '--json' '--json-format' '1' '-S' $path])
    let local = if $cached.exit_code == 0 { $cached } else {
        run-capture ['nix' 'path-info' '--json' '--json-format' '1' '-S' $path]
    }
    if $local.exit_code != 0 { return { path: $path, size: null } }
    let entry = ($local.stdout | from json | values | first)
    { path: $path, size: ($entry | get -o closureSize) }
}

def profile-candidates []: nothing -> list<string> {
    let home = ($env.HOME? | default '')
    let user = (
        if ($env.USER? | is-empty) {
            try { ^id -un | str trim } catch { '' }
        } else { $env.USER }
    )
    [
        $"/etc/profiles/per-user/($user)"
        $"($home)/.nix-profile"
        $"($home)/.local/state/nix/profiles/home-manager"
    ]
}

def detect-profile []: nothing -> string {
    pick-profile (profile-candidates)
}

# 取 closure 图：优先 cache（不下载/不构建），失败再试本地；--local-first 反序。
# 返回 { graph, source }；graph 是 path -> { narSize, references }，键即完整闭包。
# 锁 --json-format 1：键是完整 store path，且避开无格式参数的弃用警告。
def fetch-graph [paths: list<string>, --local-first]: nothing -> record {
    let cache = ($env.SIZE_CACHE? | default 'https://cache.nixos.org')
    let local = ['nix' 'path-info' '-r' '--json' '--json-format' '1']
    let cached = ['nix' 'path-info' '--store' $cache '-r' '--json' '--json-format' '1']
    let attempts = if $local_first {
        [
            { label: 'local', cmd: $local }
            { label: 'cache', cmd: $cached }
        ]
    } else {
        [
            { label: 'cache', cmd: $cached }
            { label: 'local', cmd: $local }
        ]
    }
    for attempt in $attempts {
        let res = (run-capture ($attempt.cmd | append $paths))
        if $res.exit_code == 0 {
            return { graph: ($res.stdout | from json), source: $attempt.label }
        }
    }
    { graph: {}, source: 'none' }
}

# 用仓库锁定的 nixpkgs 解析候选（不是 registry）；支持 `python3Packages.foo`。
# --existence 只查 attr 是否存在，不 force 包 derivation。
def resolve-candidates [
    root: path
    system: string
    names: list<string>
    --existence
]: nothing -> list {
    let expr = '
    let
      root = builtins.getEnv "SIZE_ROOT";
      system = builtins.getEnv "SIZE_SYSTEM";
      names = builtins.fromJSON (builtins.getEnv "SIZE_PKGS");
      existenceOnly = builtins.getEnv "SIZE_EXISTENCE" == "1";
      f = builtins.getFlake root;
      lib = f.inputs.nixpkgs.lib;
      pkgs = f.inputs.nixpkgs.legacyPackages.${system};
      exists = name:
        let
          r = builtins.tryEval (lib.hasAttrByPath (lib.splitString "." name) pkgs);
        in
          if !r.success then { name = name; status = "eval_failed"; }
          else if r.value then { name = name; status = "ok"; }
          else { name = name; status = "not_found"; };
      resolve = name:
        let
          r = builtins.tryEval (
            let
              p = lib.attrByPath (lib.splitString "." name) null pkgs;
            in
              if p == null then null
              else { storePath = p.outPath; pname = p.pname or p.name or name; }
          );
        in
          if !r.success then { name = name; status = "eval_failed"; }
          else if r.value == null then { name = name; status = "not_found"; }
          else r.value // { name = name; status = "ok"; };
    in
      map (if existenceOnly then exists else resolve) names
    '
    with-env {
        SIZE_ROOT: ($root | into string)
        SIZE_SYSTEM: $system
        SIZE_PKGS: ($names | to json --raw)
        SIZE_EXISTENCE: (if $existence { "1" } else { "0" })
    } {
        nix-eval-json $expr --expression --cwd $root
    }
}

# Nushell 只有存在裸 main 时才把 "main <sub>" 注册为子命令。
def main []: nothing -> nothing {
    print -e '子命令：absent | has | size | candidate；或 task nix:pkgs'
    exit 1
}

def "main absent" []: nothing -> nothing {
    let root = (find-repo-root)
    let findings = (package-findings $root (load-inventory $root))
    if ($findings | is-empty) {
        print 'inventory 中没有 kind = "package" 的条目'
        return
    }
    for finding in $findings {
        if $finding.status == 'candidate' {
            print $'  ERROR  ($finding.detail)'
        } else {
            print $'  ok     ($finding.detail)'
        }
    }
    if ($findings | where status == 'candidate' | is-not-empty) {
        print ''
        print -e 'absent 检查失败：本地打包的包已被 nixpkgs 收编——改用上游，或去掉 passthru.absentFromNixpkgs。'
        exit 1
    }
}

def "main has" [
    ...pkgs: string
    --system (-s): string = ''
]: nothing -> nothing {
    if ($pkgs | is-empty) {
        fail '至少给一个包名：nu pkgs.nu has <pkg>...'
    }
    let root = (find-repo-root)
    let system = (if ($system | is-empty) { current-systems | first } else { $system })
    let resolved = (resolve-candidates $root $system $pkgs --existence)
    for row in $resolved {
        print $"($row.name): ($row.status)"
    }
    if ($resolved | where status != 'ok' | is-not-empty) {
        exit 1
    }
}

def "main size" [
    --systems (-s): string = ''
    --host (-H): string = ''
]: nothing -> nothing {
    let systems_arg = (if ($systems | is-empty) { $env.SIZE_SYSTEMS? | default 'current' } else { $systems })
    let host_arg = (if ($host | is-empty) { $env.SIZE_HOST? | default '' } else { $host })
    let root = (find-repo-root)
    let cfg_path = ($env.FILE_PWD | path join '../size-budgets.yaml' | path expand)
    let cfg = (open $cfg_path)
    let cache = ($env.SIZE_CACHE? | default 'https://cache.nixos.org')
    let limit = ($cfg | get -o 'size-limit' | default 300)

    let list = (match $systems_arg {
        'all' => ['x86_64-linux' 'aarch64-darwin']
        'current' => (current-systems)
        _ => (split-csv $systems_arg)
    })

    mut failed = false

    for system in $list {
        let platform = (if ($system | str ends-with 'darwin') { 'darwin' } else { 'linux' })
        print ''
        print $'== ($system)'

        let pkgs = (collect-packages $root $system $host_arg)
        if ($pkgs | is-empty) {
            print '   没有找到任何已启用的 home 包'
            continue
        }

        let sizes = ($pkgs | get p | uniq | par-each --threads 16 {|p| query-size $p $cache })

        let rows = ($pkgs
            | group-by n
            | transpose name items
            | each {|group|
                let found = ($group.items
                    | each {|item| $sizes | where path == $item.p | get -o 0.size }
                    | compact)
                {
                    name: $group.name
                    size: (if ($found | is-empty) { null } else { $found | math max })
                }
            })

        let shared_allow = ($cfg | get -o 'allow' | default [])
        let platform_allow = ($cfg | get -o $'allow-($platform)' | default [])
        let allow = ($shared_allow | append $platform_allow | uniq)
        let deny = (($cfg | get -o 'deny' | default [])
            | append ($cfg | get -o $'deny-($platform)' | default [])
            | uniq)

        let known = ($rows | where size != null)
        let present = ($rows | get name)
        let both = ($allow | where {|name| $name in $deny })
        let denied = ($known | where {|row| $row.name in $deny })
        let over = ($known | where {|row| ($row.size / $MiB) > $limit })
        let violations = ($over | where {|row| (not ($row.name in $allow)) and (not ($row.name in $deny)) })
        let stale = ($allow | where {|name| not ($name in $present) })
        let shrinkable = ($known | where {|row| ($row.size / $MiB) <= $limit and ($row.name in $allow) })
        let unknown = ($rows | where size == null | get name | sort)

        for name in $both {
            print $'  ERROR  配置矛盾：`($name)` 同时在 allow 和 deny 里'
        }
        for row in $denied {
            print $'  ERROR  `($row.name)` 在黑名单里（实测 (($row.size / $MiB) | math floor) MiB）——移除它，或从 deny 里删掉'
        }
        for row in $violations {
            print $'  ERROR  `($row.name)` (($row.size / $MiB) | math floor) MiB > ($limit) MiB，且不在 allow 里'
        }
        for name in $stale {
            let tables = (['allow' $'allow-($platform)']
                | where {|table| $name in ($cfg | get -o $table | default []) }
                | str join ' + ')
            print $'  ERROR  ($tables) 里的 `($name)` 没有对应的已启用包'
            print '         只量 home.packages（systemPackages 不算）——删掉这条，或以后在 home 里重新启用时再加回'
        }
        for row in $shrinkable {
            print $'  NOTE   `($row.name)` 已降到 (($row.size / $MiB) | math floor) MiB（limit ($limit)），可以从 allow 移除'
        }

        print ''
        print '  —— 最大的 10 个 closure ——'
        $known
        | sort-by size --reverse
        | first 10
        | each {|row| { MiB: (($row.size / $MiB) | math floor), package: $row.name } }
        | table
        | print

        if ($unknown | is-not-empty) {
            print $'  未测量（本地构建或不在 cache）：($unknown | str join ", ")'
        }
        print $'  共 ($rows | length) 个 home 包'

        if (($both | is-not-empty) or ($denied | is-not-empty) or ($violations | is-not-empty) or ($stale | is-not-empty)) {
            $failed = true
        }
    }

    if $failed {
        print ''
        print -e 'size gate 失败。调整包清单，或改 taskfile/nix/size-budgets.yaml。'
        exit 1
    }
}

def "main candidate" [
    ...pkgs: string
    --system (-s): string = ''
    --profile (-p): string = ''
]: nothing -> nothing {
    if ($pkgs | is-empty) {
        fail '至少给一个包名：nu pkgs.nu candidate <pkg>...'
    }

    let root = (find-repo-root)
    let system = (if ($system | is-empty) { current-systems | first } else { $system })
    let profile = (if ($profile | is-empty) { detect-profile } else { $profile })
    let resolved = (resolve-candidates $root $system $pkgs)

    let base = (if ($profile | is-empty) { { graph: {}, source: 'none' } } else { fetch-graph [$profile] --local-first })
    let base_set = (if ($base.graph | is-empty) { {} } else { set-of ($base.graph | columns) })

    let empty = { nar_bytes: null, closure_bytes: null, added_bytes: null, source: 'none' }
    let rows = ($resolved | each {|r|
        let row = { requested: $r.name, attr: ($r | get -o pname | default $r.name) }
        if $r.status != 'ok' {
            $row | merge { status: $r.status } | merge $empty
        } else {
            let in_base = (($base_set | get -o $r.storePath) != null)
            let cand = (if $in_base { { graph: $base.graph, source: 'baseline' } } else { fetch-graph [$r.storePath] })
            if ($cand.graph | is-empty) {
                $row | merge { status: 'unknown' } | merge $empty
            } else {
                let cpaths = (if $in_base { closure-paths $base.graph $r.storePath } else { $cand.graph | columns })
                $row | merge {
                    status: (if $in_base { 'already_installed' } else { 'ok' })
                    nar_bytes: ($cand.graph | get -o $r.storePath | default {} | get -o narSize)
                    closure_bytes: (sum-size $cand.graph $cpaths)
                    added_bytes: (added-size $cand.graph $cpaths $base_set)
                    source: $cand.source
                }
            }
        }
    })

    {
        system: $system
        baseline: (if ($profile | is-empty) { null } else { $profile })
        baseline_paths: ($base_set | columns | length)
        packages: $rows
    } | to json --raw | print
}
