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
      homes = lib.filterAttrs (_: c: c.pkgs.stdenv.hostPlatform.system == system) (f.homeConfigurations or { });
    in
      {
        hosts = builtins.attrNames systems;
        homes = builtins.attrNames (pick homes);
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

def detect-profile []: nothing -> string {
    let home = ($env.HOME? | default '')
    let user = (
        if ($env.USER? | is-empty) {
            try { ^id -un | str trim } catch { '' }
        } else { $env.USER }
    )
    pick-profile [
        $"/etc/profiles/per-user/($user)"
        $"($home)/.nix-profile"
        $"($home)/.local/state/nix/profiles/home-manager"
    ]
}

# 取 closure 图：优先 cache（不下载/不构建），失败再试本地；--local-first 反序。
# 返回 { graph, source }；graph 是 path -> { narSize, references }，键即完整闭包。
# 用 --json 的输出，键是完整 store path。
def fetch-graph [paths: list<string>, --local-first]: nothing -> record {
    let cache = ($env.SIZE_CACHE? | default 'https://cache.nixos.org')
    let local = ['nix' 'path-info' '-r' '--json']
    let cached = ['nix' 'path-info' '--store' $cache '-r' '--json']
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

def cache-has [path: string, cache: string]: nothing -> bool {
    (run-capture ['nix' 'path-info' '--store' $cache '--json' $path]).exit_code == 0
}

# 为多个 root 取并集 closure 图：cache 里的 root 一次批量 -r，其余走本地批量/逐 root 兜底。
def fetch-graph-for-roots [roots: list<string>, cache: string]: nothing -> record {
    if ($roots | is-empty) { return {} }
    let checks = ($roots | par-each --threads 16 {|p|
        { path: $p, cached: (cache-has $p $cache) }
    })
    let cached_roots = ($checks | where cached | get path)
    let local_roots = ($checks | where {|r| not $r.cached} | get path)

    let cache_graph = if ($cached_roots | is-empty) { {} } else {
        let res = (run-capture (['nix' 'path-info' '--store' $cache '-r' '--json'] | append $cached_roots))
        if $res.exit_code == 0 { $res.stdout | from json } else {
            $cached_roots | reduce -f {} {|root, acc|
                let one = (fetch-graph [$root])
                if ($one.graph | is-not-empty) { $acc | merge $one.graph } else { $acc }
            }
        }
    }
    let local_graph = if ($local_roots | is-empty) { {} } else {
        let res = (run-capture (['nix' 'path-info' '-r' '--json'] | append $local_roots))
        if $res.exit_code == 0 { $res.stdout | from json } else {
            $local_roots | reduce -f {} {|root, acc|
                let one = (fetch-graph [$root] --local-first)
                if ($one.graph | is-not-empty) { $acc | merge $one.graph } else { $acc }
            }
        }
    }
    $cache_graph | merge $local_graph
}

# 对并集 graph 计算每个 root 的独占/PSS/gross 以及共享 path 统计。
def closure-costs [graph: record, roots: list<string>]: nothing -> record {
    let measured = ($roots | where {|p| ($graph | get -o $p) != null })
    if ($measured | is-empty) {
        return { rows: [], measured: [], union_size: 0, shared_size: 0, shared_paths: [] }
    }
    let closures = ($measured | each {|p|
        { root: $p, paths: (closure-paths $graph $p) }
    })

    let counts = ($closures
        | each {|c| $c.paths | each {|p| { path: $p } } }
        | flatten
        | group-by path
        | transpose path items
        | reduce -f {} {|r, acc| $acc | insert $r.path ($r.items | length) })

    let rows = ($closures | each {|c|
        let parts = ($c.paths | each {|p|
            let sz = ($graph | get -o $p | default {} | get -o narSize | default 0)
            let n = ($counts | get -o $p | default 1)
            { exclusive: (if $n == 1 { $sz } else { 0 }), pss: ($sz / $n), gross: $sz }
        })
        {
            root: $c.root
            exclusive: ($parts | get exclusive | math sum)
            pss: ($parts | get pss | math sum)
            gross: ($parts | get gross | math sum)
        }
    })

    let shared_paths = ($counts
        | transpose path refs
        | where refs > 1
        | each {|r|
            let sz = ($graph | get -o $r.path | default {} | get -o narSize | default 0)
            { path: $r.path, refs: $r.refs, size: $sz, score: ($sz * $r.refs) }
        })

    {
        rows: $rows
        measured: $measured
        union_size: (sum-size $graph ($graph | columns))
        shared_size: (sum-size $graph ($shared_paths | get path))
        shared_paths: $shared_paths
    }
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

        let unique_pkgs = ($pkgs | group-by p | transpose path items | each {|g|
            { path: $g.path, name: ($g.items | get -o 0.n) }
        })
        let roots = ($unique_pkgs | get path)
        let graph = (fetch-graph-for-roots $roots $cache)
        let costs = (closure-costs $graph $roots)
        let name_of = ($unique_pkgs | reduce -f {} {|r, acc| $acc | insert $r.path $r.name })

        let measured_rows = ($costs.rows | each {|r|
            {
                name: ($name_of | get $r.root)
                exclusive: $r.exclusive
                pss: $r.pss
                gross: $r.gross
            }
        })
        let grouped = ($measured_rows | group-by name | transpose name items | each {|g|
            {
                name: $g.name
                exclusive: ($g.items | get exclusive | math max)
                pss: ($g.items | get pss | math max)
                gross: ($g.items | get gross | math max)
            }
        })
        let present = ($unique_pkgs | get name | uniq)
        let rows = ($present | each {|name|
            let hit = ($grouped | where name == $name)
            if ($hit | is-empty) {
                { name: $name, exclusive: null, pss: null, gross: null }
            } else {
                $hit.0
            }
        })

        let shared_allow = ($cfg | get -o 'allow' | default [])
        let platform_allow = ($cfg | get -o $'allow-($platform)' | default [])
        let allow = ($shared_allow | append $platform_allow | uniq)
        let deny = (($cfg | get -o 'deny' | default [])
            | append ($cfg | get -o $'deny-($platform)' | default [])
            | uniq)

        let known = ($rows | where exclusive != null)
        let both = ($allow | where {|name| $name in $deny })
        let denied = ($known | where {|row| $row.name in $deny })
        let over = ($known | where {|row| ($row.exclusive / $MiB) > $limit })
        let violations = ($over | where {|row| (not ($row.name in $allow)) and (not ($row.name in $deny)) })
        let stale = ($allow | where {|name| not ($name in $present) })
        let shrinkable = ($known | where {|row| ($row.exclusive / $MiB) <= $limit and ($row.name in $allow) })
        let unknown = ($rows | where exclusive == null | get name | sort)
        let union_limit = ($cfg | get -o 'union-limit' | default null)
        let union_over = if ($union_limit == null) { false } else { (($costs.union_size / $MiB) > $union_limit) }

        for name in $both {
            print $'  ERROR  配置矛盾：`($name)` 同时在 allow 和 deny 里'
        }
        for row in $denied {
            print $'  ERROR  `($row.name)` 在黑名单里（独占 (($row.exclusive / $MiB) | math floor) MiB）——移除它，或从 deny 里删掉'
        }
        for row in $violations {
            print $'  ERROR  `($row.name)` 独占 (($row.exclusive / $MiB) | math floor) MiB > ($limit) MiB，且不在 allow 里'
        }
        for name in $stale {
            let tables = (['allow' $'allow-($platform)']
                | where {|table| $name in ($cfg | get -o $table | default []) }
                | str join ' + ')
            print $'  ERROR  ($tables) 里的 `($name)` 没有对应的已启用包'
            print '         只量 home.packages（systemPackages 不算）——删掉这条，或以后在 home 里重新启用时再加回'
        }
        for row in $shrinkable {
            print $'  NOTE   `($row.name)` 独占已降到 (($row.exclusive / $MiB) | math floor) MiB（limit ($limit)），可以从 allow 移除'
        }
        if $union_over {
            print $'  ERROR  并集 closure (($costs.union_size / $MiB) | math floor) MiB > union-limit ($union_limit) MiB'
        }

        print ''
        print '  —— 独占最大的 10 个包 ——'
        $known
        | sort-by exclusive --reverse
        | first 10
        | each {|row| { 独占MiB: (($row.exclusive / $MiB) | math floor), PSSMiB: (($row.pss / $MiB) | math floor), package: $row.name } }
        | table
        | print

        print ''
        print '  —— 共享 store path top 10（按 size × refs）——'
        if ($costs.shared_paths | is-empty) {
            print '  (无共享 path)'
        } else {
            $costs.shared_paths
            | sort-by score --reverse
            | first 10
            | each {|r| { 共享MiB: (($r.size / $MiB) | math floor), refs: $r.refs, path: $r.path } }
            | table
            | print
        }

        let covered = ($costs.measured | length)
        print $'  并集 closure: (($costs.union_size / $MiB) | math floor) MiB（共享 (($costs.shared_size / $MiB) | math floor) MiB / ($costs.shared_paths | length) paths；覆盖 ($covered)/($roots | length) 个包）'
        if ($union_limit != null) {
            print $'  union-limit: ($union_limit) MiB'
        }

        if ($unknown | is-not-empty) {
            print $'  未测量（本地构建或不在 cache）：($unknown | str join ", ")'
        }
        print $'  共 ($rows | length) 个 home 包'

        if (($both | is-not-empty) or ($denied | is-not-empty) or ($violations | is-not-empty) or ($stale | is-not-empty) or $union_over) {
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
