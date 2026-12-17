use std/assert
use ./flake-lock-issues.nu [classify-checks render-failure-body]

let mixed = [
    { name: 'lint', state: 'SUCCESS', link: 'https://example.test/1' }
    { name: 'skip', state: 'SKIPPED', link: 'https://example.test/2' }
    { name: 'neutral', state: 'NEUTRAL', link: 'https://example.test/3' }
    { name: 'test', state: 'PENDING', link: 'https://example.test/4' }
    { name: 'build', state: 'FAILURE', link: 'https://example.test/5' }
    { name: 'deploy', state: 'TIMED_OUT', link: 'https://example.test/6' }
]

let classified = (classify-checks $mixed)
assert equal ($classified.failures | length) 2
assert equal ($classified.failures | get name) ['build' 'deploy']
assert equal $classified.pending 1

let body = (render-failure-body 7 $classified.failures)
assert ($body | str starts-with 'bot PR #7 的 required checks 失败：')
assert ($body | str contains '- build: FAILURE (https://example.test/5)')
assert ($body | str contains '- deploy: TIMED_OUT (https://example.test/6)')
assert ($body | str contains '不需要手动关闭 PR。')

let ok = (classify-checks [{ name: 'lint', state: 'SUCCESS', link: 'u' }])
assert ($ok.failures | is-empty)
assert equal $ok.pending 0

let pending = (classify-checks [{ name: 'lint', state: 'IN_PROGRESS', link: 'u' }])
assert ($pending.failures | is-empty)
assert equal $pending.pending 1

print 'flake-lock-issues-test: ok'
