use std/assert
use ../base/mod.nu [with-temp-dir]
use ./closure.nu [closure-paths sum-size added-size set-of pick-profile]

let graph = {
    "/s/a": { narSize: 10, references: ["/s/b" "/s/c"] }
    "/s/b": { narSize: 20, references: ["/s/d"] }
    "/s/c": { narSize: 30, references: ["/s/d"] }
    "/s/d": { narSize: 40, references: [] }
}

let paths = (closure-paths $graph "/s/a")
assert equal ($paths | sort) ["/s/a" "/s/b" "/s/c" "/s/d"]

assert equal (sum-size $graph $paths) 100

assert equal (sum-size $graph []) 0

assert equal (added-size $graph $paths (set-of ["/s/d"])) 60

assert equal (added-size $graph $paths (set-of $paths)) 0

assert equal (added-size $graph $paths (set-of [])) 100

assert equal (sum-size $graph ["/s/missing"]) 0

with-temp-dir {|tmp|
    let target = ($tmp | path join 'real')
    mkdir $target
    let link = ($tmp | path join 'profile')
    ln -s $target $link
    assert equal (pick-profile [$tmp $link]) $link
    assert equal (pick-profile [$tmp]) ''
}

print 'closure-test: ok'
