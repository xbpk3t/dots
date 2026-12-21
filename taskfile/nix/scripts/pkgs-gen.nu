#!/usr/bin/env nu

# 从 lib/meta/facts/pkgs.nix 的树形结构生成 home/pkgs.nix。
#
# 只读 facts 的 attrset/list 形状（nix-instantiate --parse，不 eval nixpkgs）；
# 包本身仍由生成物里的 g.<path> 引用 facts，不在生成物里重复包名。
# 因此改包内容不需要 regen，只有增删/重命名节点才需要重跑。

use ../../.nu/mod.nu [fail find-repo-root print-plan run-checked]

const FACTS_REL = 'lib/meta/facts/pkgs.nix'
const OUT_REL = 'home/pkgs.nix'

def indent-str [n: int]: nothing -> string {
    if $n <= 0 { '' } else { ' ' | fill --width $n }
}

def sorted-keys []: record -> list<string> {
    columns | sort
}

def is-node [value: oneof<record, bool>]: nothing -> bool {
    ($value | describe | str starts-with record)
}

# 找到 `with pkgs; { ... }` 的根 attrset，返回 token 列表。
def facts-tokens [root: path]: nothing -> list<string> {
    let result = (run-checked [nix-instantiate --parse ($root | path join $FACTS_REL)] --cwd $root)
    let expr = ($result.stdout | str trim)
    let marker = 'with pkgs;'
    let marker_idx = ($expr | str index-of $marker)
    if $marker_idx < 0 {
        fail $'pkgs-gen: could not find `($marker)` in ($FACTS_REL)'
    }
    let after = ($expr | str substring ($marker_idx + ($marker | str length))..)
    let start = ($after | str index-of '{')
    if $start < 0 {
        fail $'pkgs-gen: could not find root attrset in ($FACTS_REL)'
    }
    let root_expr = (
        ['{' '}' '[' ']' '=' ';']
        | reduce --fold ($after | str substring $start..) {|token, acc|
            $acc | str replace --all $token (' ' + $token + ' ')
        }
    )
    $root_expr | split row --regex \s+ | where { $in | is-not-empty }
}

# 递归解析 attrset；叶子（[ ... ]）记为 true，内部节点为 record。
def parse-attrs [tokens: list<string>, start: int] {
    mut i = $start
    mut children = {}
    let n = ($tokens | length)
    while $i < $n {
        let tok = ($tokens | get --optional $i)
        if $tok == '}' {
            return {children: $children, next: ($i + 1)}
        }
        if $tok == ';' {
            $i += 1
            continue
        }
        if ($i + 2) >= $n {
            fail $'pkgs-gen: unexpected end of input at token ($i)'
        }
        let key = $tok
        let eq = ($tokens | get --optional ($i + 1))
        if $eq != '=' {
            fail $'pkgs-gen: expected `=` after `($key)`, got `($eq)`'
        }
        let value = ($tokens | get --optional ($i + 2))
        if $value == '{' {
            let parsed = (parse-attrs $tokens ($i + 3))
            $children = ($children | upsert $key $parsed.children)
            $i = $parsed.next
        } else if $value == '[' {
            mut j = ($i + 3)
            while $j < $n and (($tokens | get --optional $j) != ']') {
                $j += 1
            }
            if $j >= $n {
                fail $'pkgs-gen: unterminated list for `($key)`'
            }
            $children = ($children | upsert $key true)
            $i = ($j + 1)
        } else {
            fail $'pkgs-gen: unexpected value token `($value)` for `($key)`'
        }
    }
    fail 'pkgs-gen: unterminated attrset'
}

def leaf-paths [path: list<string>]: record -> list<string> {
    let tree = $in
    $tree
    | sorted-keys
    | each {|key|
        let child_path = ($path | append $key)
        let value = ($tree | get --optional $key)
        if (is-node $value) {
            $value | leaf-paths $child_path
        } else {
            $child_path | str join .
        }
    }
    | flatten
}

def render-options [path: list<string>, indent: int]: record -> list<string> {
    let tree = $in
    let pad = (indent-str $indent)
    let child_pad = (indent-str ($indent + 2))
    $tree
    | sorted-keys
    | each {|key|
        let child_path = ($path | append $key)
        let full = ($child_path | str join .)
        let value = ($tree | get --optional $key)
        let children = if (is-node $value) {
            $value | render-options $child_path ($indent + 2)
        } else {
            []
        }
        [
            ($pad + $key + ' = {')
            ($child_pad + 'enable = lib.mkEnableOption "' + $full + ' packages";')
            ...$children
            ($pad + '};')
        ]
    }
    | flatten
}

# 生成 `config.modules` 的父开关默认继承：子节点默认跟随父节点 enable。
def render-inherit [path: list<string>, indent: int]: record -> list<string> {
    let tree = $in
    let pad = (indent-str $indent)
    let child_pad = (indent-str ($indent + 2))
    $tree
    | sorted-keys
    | each {|key|
        let child_path = ($path | append $key)
        let value = ($tree | get --optional $key)
        if ((is-node $value) or ($path | is-not-empty)) {
            let parent_lines = if ($path | is-not-empty) {
                let parent = ($path | str join .)
                let cond = $'config.modules.($parent).enable'
                [($child_pad + 'enable = lib.mkIf ' + $cond + ' (lib.mkDefault true);')]
            } else {
                []
            }
            let children = if (is-node $value) {
                $value | render-inherit $child_path ($indent + 2)
            } else {
                []
            }
            [
                ($pad + $key + ' = {')
                ...$parent_lines
                ...$children
                ($pad + '};')
            ]
        } else {
            []
        }
    }
    | flatten
}

def render-packages [leaves: list<string>, indent: int]: nothing -> list<string> {
    let pad = (indent-str ($indent + 2))
    let body = (
        $leaves
        | each {|leaf|
            let last = ($leaf | split row . | last)
            let flag = $'config.modules.($leaf).enable'
            let cond = if $last == linux {
                'lib.optionals (' + $flag + ' && pkgs.stdenv.hostPlatform.isLinux)'
            } else if $last == darwin {
                'lib.optionals (' + $flag + ' && pkgs.stdenv.hostPlatform.isDarwin)'
            } else {
                'lib.optionals ' + $flag
            }
            $pad + '(' + $cond + ' g.' + $leaf + ')'
        }
    )
    [
        ((indent-str $indent) + 'home.packages = lib.concatLists [')
        ...$body
        ((indent-str $indent) + '];')
    ]
}

def render-module [tree: record]: nothing -> string {
    let leaves = ($tree | leaf-paths [])
    let lines = [
        '# @generated by `task nix:pkgs:gen` from lib/meta/facts/pkgs.nix — do not edit.'
        '{ config, lib, mylib, pkgs, ... }:'
        let
        '  g = mylib.pkgsMeta { inherit pkgs; };'
        in
        '{'
        '  options = {'
        '    modules = {'
        ...($tree | render-options [] 6)
        '    };'
        '  };'
        ''
        '  config = {'
        '    modules = {'
        ...($tree | render-inherit [] 6)
        '    };'
        ''
        ...(render-packages $leaves 4)
        '  };'
        '}'
    ]
    let body = ($lines | str join (char newline) | str trim)
    $body + (char newline)
}

def main [
    --dry-run # 只打印计划，不落盘
]: nothing -> nothing {
    let root = (find-repo-root)
    let tokens = (facts-tokens $root)
    let starts = ($tokens | enumerate | where item == '{' | get index)
    if ($starts | is-empty) {
        fail 'pkgs-gen: root attrset token not found'
    }
    let start = ($starts | first)
    let parsed = (parse-attrs $tokens ($start + 1))
    let content = (render-module $parsed.children)
    let out_path = ($root | path join $OUT_REL)
    if $dry_run {
        print-plan pkgs-gen {output: $OUT_REL} --commands [$'nixfmt ($out_path)']
        return
    }
    try {
        $content | save --force $out_path
    } catch {|err|
        fail $'pkgs-gen: failed to save ($OUT_REL): ($err.msg)'
    }
    run-checked [nixfmt $out_path] --cwd $root
    print $'generated ($OUT_REL)'
}
