#!/usr/bin/env nu

use ../../.nu/mod.nu [fail print-command run-checked]

def normalize-debloat-group [
    items: list<any>
    action_name: string
    config_abs: string
]: nothing -> list<record> {
    let items_type = ($items | describe)

    # 重要：grouped debloat config 下，每个 action key 的值必须仍然是数组。
    # 这里同时接受 `list<...>` 与 `table<...>`，避免 Nushell 对 YAML 的解析差异导致误判。
    if not (
        ($items_type | str starts-with 'list<')
        or ($items_type | str starts-with 'table<')
    ) {
        fail $'Invalid debloat group in config: ($config_abs)' --hint $'Expected array under action key `($action_name)`, got: ($items_type)'
    }

    $items | each {|item|
        let item_type = ($item | describe)

        if not ($item_type | str starts-with 'record') {
            fail $'Invalid debloat item in config: ($config_abs)' --hint $'Expected record in action key `($action_name)`, got: ($item_type)'
        }

        let package_name = ($item.pkg? | default '' | str trim)
        if $package_name == '' {
            fail $'Missing pkg field in debloat config: ($config_abs)' --hint $'Action key `($action_name)` contains item without pkg: ($item | to nuon)'
        }

        {
            pkg: $package_name
            act: $action_name
            des: ($item.des? | default '')
        }
    }
}

# 读取并校验 debloat manifest。
def load-debloat-config [config_path: string]: nothing -> list<record> {
    let config_abs = ($config_path | path expand)

    if not ($config_abs | path exists) {
        fail $'Config file not found: ($config_abs)'
    }

    let config = (
        try {
            open $config_abs
        } catch {|err|
            fail $'Failed to read debloat config ($config_abs): ($err.msg)'
        }
    )
    let config_type = ($config | describe)

    # 重要：当前支持两种 debloat manifest 结构：
    # 1. legacy flat list：每项自己声明 `act`
    # 2. grouped record：顶层按 `disable-user` / `uninstall-user0` 分组
    # grouped 写法更适合长期维护，因为 action 不需要在每一项重复书写。
    if ($config_type | str starts-with 'record') {
        let disable_items = ($config.'disable-user'? | default [])
        let uninstall_items = ($config.'uninstall-user0'? | default [])

        let normalized_disable = (normalize-debloat-group $disable_items 'disable-user' $config_abs)
        let normalized_uninstall = (normalize-debloat-group $uninstall_items 'uninstall-user0' $config_abs)

        return ($normalized_disable | append $normalized_uninstall)
    }

    # 兼容 legacy flat list 格式。
    if not (
        ($config_type | str starts-with 'list<')
        or ($config_type | str starts-with 'table<')
    ) {
        fail $'Invalid debloat config: ($config_abs)' --hint $'Expected top-level grouped record or flat array, got: ($config_type)'
    }

    $config
}

def normalize-user-id [user_id: string]: nothing -> string {
    let normalized = ($user_id | str trim)
    if ($normalized | is-empty) {
        fail 'user-id must not be empty'
    }
    if not ($normalized =~ '^\d+$') {
        fail $'user-id must be a non-negative integer, got: ($user_id)'
    }
    $normalized
}

def run-adb [args: list<string>]: nothing -> record {
    run-checked (['adb'] | append $args)
}

# 当前实现只面向单设备；如果没有 device，这里直接失败。
def ensure-adb-device []: nothing -> nothing {
    let result = (run-adb ['get-state'])
    let state = ($result.stdout | str trim)

    if $state != 'device' {
        fail $'adb device state is not ready: ($state)'
    }
}

def get-installed-packages [user_id: string]: nothing -> list<string> {
    run-adb ['shell' 'pm' 'list' 'packages' '--user' $user_id]
    | get stdout
    | lines
    | each {|line| $line | str trim | str replace 'package:' '' }
    | where {|line| $line != '' }
    | sort
}

def get-disabled-packages [user_id: string]: nothing -> list<string> {
    run-adb ['shell' 'pm' 'list' 'packages' '-d' '--user' $user_id]
    | get stdout
    | lines
    | each {|line| $line | str trim | str replace 'package:' '' }
    | where {|line| $line != '' }
    | sort
}

def ensure-package-field [item: record]: nothing -> string {
    let package_name = ($item.pkg? | default '')

    if ($package_name | str trim) == '' {
        fail $'Missing pkg field in item: ($item | to nuon)'
    }

    $package_name
}

def ensure-debloat-action [item: record]: nothing -> string {
    let action_name = ($item.act? | default '')

    if ($action_name not-in ['disable-user' 'uninstall-user0']) {
        fail $'Unsupported debloat act: ($action_name)'
    }

    $action_name
}

def apply-disable-user [package_name: string, user_id: string]: nothing -> string {
    run-adb ['shell' 'pm' 'disable-user' '--user' $user_id $package_name] | ignore
    'applied'
}

def apply-uninstall-user0 [package_name: string, user_id: string]: nothing -> string {
    run-adb ['shell' 'pm' 'uninstall' '--user' $user_id $package_name] | ignore
    'applied'
}

def "main debloat-check" [
    --config (-c): string
    --user-id (-u): string = '0'
]: nothing -> table {
    let checked_user_id = (normalize-user-id $user_id)
    let packages = (load-debloat-config $config)

    ensure-adb-device

    let installed_packages = (get-installed-packages $checked_user_id)
    let disabled_packages = (get-disabled-packages $checked_user_id)

    $packages
    | each {|item|
        let package_name = (ensure-package-field $item)
        let action_name = (ensure-debloat-action $item)

        let status = if $action_name == 'disable-user' {
            if ($disabled_packages | any {|pkg| $pkg == $package_name }) {
                'done'
            } else {
                'pending'
            }
        } else if ($installed_packages | any {|pkg| $pkg == $package_name }) {
            'pending'
        } else {
            'done'
        }

        {
            pkg: $package_name
            act: $action_name
            status: $status
            des: ($item.des? | default '')
        }
    }
    | sort-by act pkg
    | table -e
}

def "main debloat-apply" [
    --config (-c): string
    --user-id (-u): string = '0'
    --dry-run
]: nothing -> nothing {
    let checked_user_id = (normalize-user-id $user_id)
    let packages = (load-debloat-config $config)

    ensure-adb-device

    let installed_packages = (get-installed-packages $checked_user_id)
    let disabled_packages = (get-disabled-packages $checked_user_id)

    $packages | each {|item|
        let package_name = (ensure-package-field $item)
        let action_name = (ensure-debloat-action $item)

        if $action_name == 'disable-user' {
            if ($disabled_packages | any {|pkg| $pkg == $package_name }) {
                print $'[skip] ($package_name) already disabled'
            } else if $dry_run {
                print-command ['adb' 'shell' 'pm' 'disable-user' '--user' $checked_user_id $package_name]
            } else {
                print $'[apply] disable-user ($package_name)'
                apply-disable-user $package_name $checked_user_id | ignore
            }
        } else if ($installed_packages | any {|pkg| $pkg == $package_name }) {
            if $dry_run {
                print-command ['adb' 'shell' 'pm' 'uninstall' '--user' $checked_user_id $package_name]
            } else {
                print $'[apply] uninstall-user0 ($package_name)'
                apply-uninstall-user0 $package_name $checked_user_id | ignore
            }
        } else {
            print $'[skip] ($package_name) already not installed for user ($checked_user_id)'
        }
    } | ignore
}

def main [] {
    print 'Usage: droid.nu <debloat-check|debloat-apply> [flags]'
}
