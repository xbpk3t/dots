#!/usr/bin/env nu

use ../../.nu/mod.nu [assert-dir fail find-repo-root print-plan require-command run-capture]


const NAME_PATTERN = '^[a-z0-9]+(-[a-z0-9]+)*$'
const REQUIRED_BASE_FILES = ['default.nix' 'home.nix']
const SYSTEM_MANAGER_BASES = ['sm-vps']

def validate-segment [label: string, value: string]: nothing -> nothing {
    if ($value | is-empty) {
        fail $'($label) 不能为空'
    }
    if not ($value =~ $NAME_PATTERN) {
        fail $'($label) 必须匹配 [a-z0-9]+(-[a-z0-9]+)*，实际是 "($value)"'
    }
}

def validate-base [root: path, base: string]: nothing -> path {
    let hosts_root = $root | path join 'hosts'
    assert-dir $hosts_root --label 'hosts' | ignore
    let entries = (try {
        ls $hosts_root
    } catch {|err|
        fail $'failed to list hosts: ($err.msg)'
    })
    let available = (
        $entries
        | where type == dir
        | get name
        | each {|p| $p | path basename }
        | where {|b|
            let dir = $hosts_root | path join $b '_base'
            (
                ($b not-in $SYSTEM_MANAGER_BASES)
                and ($REQUIRED_BASE_FILES | all {|f| (($dir | path join $f) | path exists) })
            )
        }
        | sort
    )
    let path = $hosts_root | path join $base '_base'
    if not ($path | path exists) {
        fail $'base 不存在: hosts/($base)/_base。可选: ($available | str join ", ")'
    }
    if not ($base in $available) {
        fail $'base 不可用: hosts/($base)/_base（需要 default.nix + home.nix，且不能是 systemManager）。可选: ($available | str join ", ")'
    }
    $path
}

def render-meta [family: string, machine: string, state_version: string, base: string]: nothing -> string {
    let role = if $base == 'nixos-vps' { 'vps' } else { 'ws' }
    let form = if $base == 'nixos-ws' { 'physical' } else { 'vm' }
    $'# ($machine): fleet-visible facts only.
# 节点名由路径 hosts/($family)/($machine) 派生为 "($family)-($machine)"。
#
# TODO: 到货/入网后补齐下面几项：
#   comments.online = true
#   tailscale.ip = "<tailscale ip -4 的输出>"
#   deploy = { remoteBuild = true; };   # 想远程部署才加
#   infra.nezha.agent.uuid：VPS base 默认开 nezha agent，没 uuid 会 eval 失败；
#   用 `uuidgen` 生成一次后固定（dashboard 靠它去重）。若这台机器不跑 nezha，
#   在 default.nix 里 mkForce 关掉 modules.infra.nezha.agent.enable。
{
  kind = "nixos";
  system = "x86_64-linux";
  stateVersion = "($state_version)";

  comments = {
    lifecycle = "staging";
    online = false;
    owner = "luck";
    hosting = {
      form = "($form)";
      # provider = "<tencent-cloud|racknerd|volcengine|...>";  # vm/pa 才需要
    };
    # billing = { endDate = "YYYY-MM-DD"; autoRenew = false; };  # 仅付费机
  };

  tailscale = {
    role = "($role)";
  };

  ssh = {
    # 未入网前先用 MagicDNS 名占位，满足 fleet 可寻址断言。
    host = "($family)-($machine)";
  };
}
'
}

def render-default [family: string, base: string]: nothing -> string {
    let base_import = if $family == $base { '../../_base' } else { $'../../../($base)/_base' }
    $'{ lib, ... }:
{
  imports = [
    ($base_import)
    # sops secrets：user-group.nix 等模块要读 ME_PASS_HASH 等 secret，
    # 缺这一行 eval 会直接报 attribute 缺失。
    ../../../../secrets/default.nix
  ];

  # TODO: 机器级差异写在这里（引导器、网卡形态、GPU、电源策略）。
  # 类型层已经在 hosts/($base)/_base 里给了 mkDefault 基线，这里只写覆盖。

  # VPS base 默认开 nezha agent，但它要求每台机器一个固定 uuid。
  # 模板默认关掉：新机器先能 eval 通过，要监控时再生成 uuid 并打开。
  #   modules.infra.nezha.agent = {
  #     enable = true;
  #     uuid = "<uuidgen 的输出>";
  #   };
  modules.infra.nezha.agent.enable = lib.mkForce false;
}
'
}

def render-home [family: string, base: string]: nothing -> string {
    let base_import = if $family == $base { '../../_base/home.nix' } else { $'../../../($base)/_base/home.nix' }
    $'{ ... }:
{
  imports = [
    ($base_import)
  ];

  # TODO: 节点级 home 差异写在这里。类型层的开关见 hosts/($base)/_base/home.nix。
}
'
}

def create-target [root: path, base: string, target: path]: nothing -> nothing {
    let base_dir = $root | path join 'hosts' $base '_base'
    for f in $REQUIRED_BASE_FILES {
        let src = $base_dir | path join $f
        if not ($src | path exists) {
            fail $'base 缺少模板文件: ($src)'
        }
    }
    try {
        mkdir ($target | path join '_nixos') ($target | path join '_homeManager')
    } catch {|err|
        fail $'failed to create target directory ($target): ($err.msg)'
    }
    null
}

def eval-check [root: path, node: string]: nothing -> bool {
    let expr = $'.#nixosConfigurations.($node).config.system.build.toplevel.drvPath'
    let result = (run-capture ['nix' 'eval' '--impure' '--raw' $expr] --cwd $root)
    if $result.exit_code != 0 {
        print --stderr '✗ eval 失败，正在删除刚建的目录：'
        print --stderr ($result.stderr | str trim)
        return false
    }
    print $'✓ eval 通过：($result.stdout | str trim)'
    true
}

# git 是外部依赖。它不在 PATH 里时，脚本要给出清楚错误而不是半途炸开：
# flake eval 只看得见 git 索引里的文件，没有 git 就无法验证新 host。
def require-git []: nothing -> string {
    require-command 'git'
}

def main [
    family: string
    machine: string
    --base: string = ''
    --dry-run
] {
    validate-segment 'family' $family
    validate-segment 'machine' $machine

    let git = require-git

    let root = (find-repo-root)
    let base_name = if ($base | is-empty) { $family } else { $base }
    let base_dir = (validate-base $root $base_name)
    let node = $'($family)-($machine)'
    let target = $root | path join 'hosts' $family $machine
    # git 要相对仓库根的路径：绝对路径在 git rm 里行为不一致。
    let rel = $'hosts/($family)/($machine)'

    if ($target | path exists) {
        fail $'目录已存在: ($target)'
    }

    let family_dir = $root | path join 'hosts' $family
    let family_preexisting = ($family_dir | path exists)
    if ($family_dir | path exists) {
        let existing = (
            try { ls $family_dir } catch {|_| [] }
            | where type == dir
            | get name
            | where {|p| (($p | path join 'meta.nix') | path exists) }
        )
        if ($existing | is-not-empty) {
            print --stderr $'注意：hosts/($family) 已有节点 ($existing | length) 个，新节点必须同 kind（nixos）。'
        }
    }

    print $'■ 计划：'
    print $'  base   : hosts/($base_name)/_base  (($base_dir))'
    print $'  target : ($target)'
    print $'  node   : ($node)'
    print $'  文件   : meta.nix _nixos/default.nix _homeManager/home.nix'

    if $dry_run {
        print-plan 'new-host' {
            base: $'hosts/($base_name)/_base'
            target: $target
            node: $node
            files: 'meta.nix _nixos/default.nix _homeManager/home.nix'
        } --commands [
            $'git add -- ($rel)'
            $'nix eval --impure --raw .#nixosConfigurations.($node).config.system.build.toplevel.drvPath'
        ] --cleanup [
            $'rm -rf ($target)'
            $'git rm --cached -r --quiet --ignore-unmatch -- ($rel)'
        ]
        print ''
        print '⚠ --dry-run：未落盘'
        return
    }

    try {
        create-target $root $base_name $target
        let state_version = '26.05'
        render-meta $family $machine $state_version $base_name | save --force ($target | path join 'meta.nix')
        render-default $family $base_name | save --force ($target | path join '_nixos' 'default.nix')
        render-home $family $base_name | save --force ($target | path join '_homeManager' 'home.nix')

        # flake eval 只看得见 git 索引里的文件；新目录必须先 add 才能被求值。
        let add = (run-capture [$git 'add' '--' $rel] --cwd $root)
        if $add.exit_code != 0 {
            fail $'git add 失败：($add.stderr | str trim)'
        }

        if not (eval-check $root $node) {
            fail 'eval 未通过'
        }
    } catch {|err|
        # 先删工作区目录，再从索引里移除（顺序反了 git rm --cached 会抱怨文件不存在）。
        if ($target | path exists) { rm --recursive $target }
        if (not $family_preexisting) and ($family_dir | path exists) and ((ls $family_dir | is-empty)) {
            rm --recursive $family_dir
        }
        let undo = (run-capture [$git 'rm' '--cached' '-r' '--quiet' '--ignore-unmatch' '--' $rel] --cwd $root)
        if $undo.exit_code != 0 {
            print --stderr $'⚠ 清理 git 索引失败，请手动执行：git rm --cached -r ($rel)'
        }
        fail $'已回滚（目录与 git 索引都已清理）：($err.msg)'
    }

    print ''
    print '下一步：'
    print $'  1. 按实际机器补 hardware.nix（facter 报告 / 磁盘 / GPU）'
    print $'  2. task nix:prov FLAKE=.#($node) HOST=root@<ip> PHASES=disko,install'
}
