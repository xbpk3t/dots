use std/assert
use ./drift-issue.nu [report-hash]

let md = "# report\n\n<!-- reportHash: deadbeef0123 -->\n"
assert equal (report-hash $md) 'deadbeef0123'

let second = "<!-- reportHash: aaaa -->\n<!-- reportHash: bbbb -->\n"
assert equal (report-hash $second) 'aaaa'

let err = (try { report-hash 'no hash here' } catch {|e| $e })
assert ($err.msg | str contains 'reportHash')

print 'drift-issue-test: ok'
