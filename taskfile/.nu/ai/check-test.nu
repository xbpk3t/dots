use std/assert
use ../base/mod.nu [with-temp-dir]
use ./check.nu [check-dir]

def valid-body [] {
    "## task\n\n### is\n\nx\n\n## output\n\n**交付：** x\n\n### template\n\n```markdown\nx\n```\n"
}

def md-prompt [role: string, desc: string, pipeline: list, internal: bool, body: string] {
    mut head = ['---' $"role: ($role)" $"desc: ($desc)"]
    if $internal { $head = ($head | append 'internal: true') }
    if ($pipeline | is-not-empty) {
        $head = ($head | append 'pipeline:')
        for p in $pipeline { $head = ($head | append $"  - ($p)") }
    }
    $head = ($head | append '---' '')
    ($head | append $body | str join "\n")
}

def check-files [files: list] {
    with-temp-dir {|dir|
        for f in $files {
            ($f.content) | save --force ($dir | path join $f.name)
        }
        check-dir $dir
    }
}

def has-msg [res: record, sub: string] {
    not (($res.issues | where {|i| ($i.message | str contains $sub)}) | is-empty)
}

# valid atom / composite
let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false (valid-body))}])
assert equal $res.files 1
assert equal ($res.issues | length) 0

let res = (check-files [
    {name: 'a.md', content: (md-prompt 'composite' 'x' ['b'] false (valid-body))}
    {name: 'b.md', content: (md-prompt 'atom' 'x' [] false (valid-body))}
])
assert equal ($res.issues | length) 0

# missing frontmatter / bad role / unknown key
let res = (check-files [{name: 'a.md', content: "# Title\n"}])
assert equal ($res.issues | length) 1
assert (has-msg $res 'missing frontmatter')
assert equal $res.errors 1

let res = (check-files [{name: 'a.md', content: (md-prompt 'nope' 'x' [] false (valid-body))}])
assert (has-msg $res 'role must be atom|composite')
assert equal ($res.issues | length) 1

let res = (check-files [{name: 'a.md', content: ("---\nrole: atom\nstatus: draft\n---\n\n" + (valid-body))}])
assert equal ($res.issues | length) 1
assert (has-msg $res 'unknown frontmatter key "status"')

# pipeline rules
let res = (check-files [{name: 'a.md', content: (md-prompt 'composite' 'x' [] false (valid-body))}])
assert (has-msg $res 'composite requires non-empty pipeline')
assert equal ($res.issues | length) 1

let res = (check-files [
    {name: 'a.md', content: (md-prompt 'atom' 'x' ['b'] false (valid-body))}
    {name: 'b.md', content: (md-prompt 'atom' 'x' [] false (valid-body))}
])
assert (has-msg $res 'atom must not declare pipeline')
assert equal ($res.issues | length) 1

let res = (check-files [{name: 'a.md', content: (md-prompt 'composite' 'x' ['ghost'] false (valid-body))}])
assert (has-msg $res 'pipeline target "ghost" has no routable prompt')
assert equal ($res.issues | length) 1

let res = (check-files [{name: 'a.md', content: (md-prompt 'composite' 'x' ['a'] false (valid-body))}])
assert (has-msg $res 'pipeline includes itself')
assert equal ($res.issues | length) 1

let res = (check-files [
    {name: 'a.md', content: (md-prompt 'composite' 'x' ['b' 'b'] false (valid-body))}
    {name: 'b.md', content: (md-prompt 'atom' 'x' [] false (valid-body))}
])
assert equal ($res.issues | length) 1
assert equal $res.issues.0?.severity 'warning'
assert (has-msg $res 'duplicate pipeline entry')

# markdown structure
let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false ("# Title\n\n" + (valid-body)))}])
assert equal ($res.issues | length) 1
assert (has-msg $res 'H1 heading')
assert equal $res.issues.0?.severity 'error'

let fence_body = "## task\n\n### is\n\nx\n\n## output\n\n**交付：** x\n\n### template\n\n```text\n# comment\n```\n"
let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false $fence_body)}])
assert equal ($res.issues | length) 0

mut long = ''
for i in 0..<3010 { $long = $long + 'a' }
let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false ((valid-body) + $long))}])
assert equal ($res.issues | length) 1
assert equal $res.issues.0?.severity 'warning'
assert (has-msg $res 'chars >')
assert equal $res.errors 0

let dup_body = "## task\n\n### is\n\nx\n\n## workflow\n\n## workflow\n\n## output\n\n**交付：** x\n\n### template\n\nx\n"
let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false $dup_body)}])
assert (has-msg $res 'duplicate H2')
assert equal $res.errors 0

let empty_body = "## task\n\n### is\n\nx\n\n## workflow\n\n## output\n\n**交付：** x\n\n### template\n\nx\n"
let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false $empty_body)}])
assert equal ($res.issues | length) 1
assert equal $res.issues.0?.severity 'warning'
assert (has-msg $res 'empty H2')

let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false ((valid-body) + "\n```text\nx\n"))}])
assert equal ($res.issues | length) 1
assert equal $res.issues.0?.severity 'warning'
assert (has-msg $res 'unclosed')

let res = (check-files [
    {name: 'a.md', content: (md-prompt 'composite' 'x' ['b'] false (valid-body))}
    {name: 'b.md', content: (md-prompt 'composite' 'x' ['a'] false (valid-body))}
])
assert equal ($res.issues | length) 1
assert (has-msg $res 'pipeline cycle')

# hidden files / line numbers / fences / BOM
let res = (check-files [
    {name: 'a.md', content: (md-prompt 'composite' 'x' ['hidden'] false (valid-body))}
    {name: '.hidden.md', content: (md-prompt 'atom' 'x' [] true (valid-body))}
])
assert equal ($res.issues | length) 1
assert (has-msg $res 'pipeline target "hidden" has no routable prompt')

let res = (check-files [{name: '.hidden.md', content: (md-prompt 'atom' 'x' [] true ("# Title\n\n" + (valid-body)))}])
assert equal ($res.issues | length) 1
assert (has-msg $res 'H1 heading')

let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false ("# Title\n\n" + (valid-body)))}])
assert (has-msg $res 'H1 heading at line 6')

let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false ((valid-body) + "\n    # not a heading\n\t# not a heading\n"))}])
assert equal ($res.issues | length) 0

let indented_fence_body = "    ```\n# real heading\n    ```\n\n" + (valid-body)
let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false $indented_fence_body)}])
assert equal ($res.issues | length) 1
assert (has-msg $res 'H1 heading at line 7')

let res = (check-files [{name: 'a.md', content: ("\u{feff}" + (md-prompt 'atom' 'x' [] false (valid-body)))}])
assert equal ($res.issues | length) 0

let block_content = "---\nrole: composite\ndesc: |\n  step one\n  ---\n  step two\npipeline:\n  - b\n---\n\n" + (valid-body)
let res = (check-files [
    {name: 'a.md', content: $block_content}
    {name: 'b.md', content: (md-prompt 'atom' 'x' [] false (valid-body))}
])
assert equal ($res.issues | length) 0

# duplicate stems / shadowed self reference
with-temp-dir {|dir|
    (md-prompt 'composite' 'x' ['brk'] false (valid-body)) | save --force ($dir | path join 'x.md')
    (md-prompt 'atom' 'x' [] false (valid-body)) | save --force ($dir | path join 'brk.md')
    mkdir ($dir | path join 'zzz')
    (md-prompt 'composite' 'x' ['x'] false (valid-body)) | save --force ($dir | path join 'zzz' 'brk.md')
    let res = (check-dir $dir)
    assert equal ($res.issues | length) 1
    assert equal $res.issues.0?.severity 'warning'
    assert equal $res.issues.0?.path ($dir | path join 'zzz' 'brk.md')
    assert (has-msg $res 'duplicate routing name "brk"')
    assert (not (has-msg $res 'pipeline cycle'))
}

with-temp-dir {|dir|
    (md-prompt 'atom' 'x' [] false (valid-body)) | save --force ($dir | path join 'brk.md')
    mkdir ($dir | path join 'zzz')
    (md-prompt 'composite' 'x' ['brk'] false (valid-body)) | save --force ($dir | path join 'zzz' 'brk.md')
    let res = (check-dir $dir)
    assert equal ($res.issues | length) 1
    assert equal $res.issues.0?.severity 'warning'
    assert (has-msg $res 'duplicate routing name "brk"')
    assert (not (has-msg $res 'pipeline includes itself'))
}

with-temp-dir {|dir|
    "# no frontmatter\n" | save --force ($dir | path join 'a.md')
    let res = (check-dir $dir)
    assert equal ($res.issues | length) 1
    assert equal $res.issues.0?.path ($dir | path join 'a.md')
    assert (not ($res.issues.0?.message | str contains $dir))
    assert (has-msg $res 'missing frontmatter')
}

# schema checks
let upper_body = "## task\n\n### Is\n\nx\n\n## output\n\n**交付：** x\n\n### template\n\nx\n"
let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false $upper_body)}])
assert ($res.errors > 0)
assert (has-msg $res 'lowercase English')

let cjk_body = "## task\n\n### 是\n\nx\n\n## output\n\n**交付：** x\n\n### template\n\nx\n"
let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false $cjk_body)}])
assert ($res.errors > 0)
assert (has-msg $res 'lowercase English')

let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false "## output\n\n**交付：** x\n\n### template\n\nx\n")}])
assert (has-msg $res 'missing H2 "task"')

let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false "## task\n\n### is\n\nx\n")}])
assert (has-msg $res 'missing H2 "output"')

let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false "## task\n\n### input\n\n- x\n\n## output\n\n**交付：** x\n\n### template\n\nx\n")}])
assert (has-msg $res 'task missing ### is')

let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false "## task\n\n### is\n\nx\n\n## rules\n\n### must not\n\n- x\n\n## output\n\n**交付：** x\n\n### template\n\nx\n")}])
assert (has-msg $res 'rules missing ### must')

let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false "## task\n\n### why\n\nx\n\n## output\n\n**交付：** x\n\n### template\n\nx\n")}])
assert (has-msg $res 'H3 "why" not allowed under "task"')

let what_body = "## task\n\n### what\n\nphilosophy\n\n### is\n\nx\n\n## output\n\n**交付：** x\n\n### template\n\nx\n"
let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false $what_body)}])
assert equal $res.errors 0

let order_body = "## task\n\n### input\n\n- x\n\n### is\n\nx\n\n## output\n\n**交付：** x\n\n### template\n\nx\n"
let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false $order_body)}])
assert (has-msg $res 'out of order under "task"')

let numbered_body = "## task\n\n### is\n\nx\n\n## workflow\n\n### 1. explore\n\nx\n\n## output\n\n**交付：** x\n\n### template\n\nx\n"
let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false $numbered_body)}])
assert (has-msg $res 'unnumbered')

let both_body = "## task\n\n### is\n\nx\n\n## output\n\n**交付：** x\n\n### template\n\nx\n\n### struct\n\nx\n"
let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false $both_body)}])
assert (has-msg $res 'exactly one of ### template / ### struct')

let no_tmpl_body = "## task\n\n### is\n\nx\n\n## output\n\n**交付：** x\n"
let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false $no_tmpl_body)}])
assert (has-msg $res 'exactly one of ### template / ### struct')

let hint_body = "## task\n\n### is\n\nx\n\n## output\n\n**交付：** x\n\n### hint\n\n- x\n\n### template\n\nx\n"
let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false $hint_body)}])
assert (has-msg $res '### hint must be last')

let verify_body = "## task\n\n### is\n\nx\n\n## workflow\n\n### verify\n\nx\n\n### explore\n\nx\n\n## output\n\n**交付：** x\n\n### template\n\nx\n"
let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false $verify_body)}])
assert (has-msg $res '### verify must be the last')

let deliver_body = "## task\n\n### is\n\nx\n\n## output\n\n### template\n\nx\n"
let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false $deliver_body)}])
assert (has-msg $res 'missing **交付：**')

let h2order_body = "## output\n\n**交付：** x\n\n### template\n\nx\n\n## task\n\n### is\n\nx\n"
let res = (check-files [{name: 'a.md', content: (md-prompt 'atom' 'x' [] false $h2order_body)}])
assert (has-msg $res 'out of order')

# internal / dot filename consistency
let res = (check-files [{name: '.hidden.md', content: (md-prompt 'atom' 'x' [] false (valid-body))}])
assert ($res.errors > 0)
assert (has-msg $res 'must match dot filename')

let res = (check-files [{name: 'visible.md', content: (md-prompt 'atom' 'x' [] true (valid-body))}])
assert ($res.errors > 0)
assert (has-msg $res 'must match dot filename')

let res = (check-files [{name: '.hidden.md', content: (md-prompt 'atom' 'x' [] true (valid-body))}])
assert equal ($res.issues | length) 0

print 'check-test: ok'
