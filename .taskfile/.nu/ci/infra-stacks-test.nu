use std/assert
use ./infra-stacks.nu [select-stacks]

let all = ['infra/stacks/a' 'infra/stacks/b']
assert equal (select-stacks $all 'all') $all
assert equal (select-stacks $all '') $all
assert equal (select-stacks $all 'infra/stacks/b') ['infra/stacks/b']
assert equal (select-stacks $all 'infra/stacks/c') []

print 'infra-stacks-test: ok'
