use std/assert
use ./closure.nu [closure-paths sum-size added-size set-of pick-profile]

# a -> b, c; b -> d; c -> d
let graph = {
    "/s/a": { narSize: 10, references: ["/s/b" "/s/c"] }
    "/s/b": { narSize: 20, references: ["/s/d"] }
    "/s/c": { narSize: 30, references: ["/s/d"] }
    "/s/d": { narSize: 40, references: [] }
}

# 闭包去重且含 root 自身。
let paths = (closure-paths $graph "/s/a")
assert equal ($paths | sort) ["/s/a" "/s/b" "/s/c" "/s/d"]

# Closure = 全部可达路径之和。
assert equal (sum-size $graph $paths) 100

# 空输入不报错。
assert equal (sum-size $graph []) 0

# Added = 闭包里不在 baseline 的部分：baseline 已有 d（40），剩 60。
assert equal (added-size $graph $paths (set-of ["/s/d"])) 60

# baseline 覆盖全部 -> Added 0。
assert equal (added-size $graph $paths (set-of $paths)) 0

# baseline 为空 -> Added 等于 Closure。
assert equal (added-size $graph $paths (set-of [])) 100

# 图里缺的路径按 0 计。
assert equal (sum-size $graph ["/s/missing"]) 0

# 只有 symlink 才算 profile；目录被跳过。
let tmp = (^mktemp -d | str trim)
try {
    let target = ($tmp | path join 'real')
    mkdir $target
    let link = ($tmp | path join 'profile')
    ln -s $target $link
    assert equal (pick-profile [$tmp $link]) $link
    assert equal (pick-profile [$tmp]) ''
} finally {
    rm -rf $tmp
}

print 'closure-test: ok'
