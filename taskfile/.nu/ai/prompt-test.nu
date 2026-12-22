use std/assert
use ../base/mod.nu [with-temp-dir]
use ./prompt.nu [
    analyze-markdown
    analyze-markdown-from
    available-names
    collect-markdown
    index-dir
    parse-frontmatter
    prompt-list-name
    prompt-stem
    resolve-prompt
    skip-hidden
    split-frontmatter
    try-load-prompt
]

def write-file [path: string, content: string] {
    $content | save --force $path
}

def sample-prompt [role: string, desc: string, pipeline: list, internal: bool, body: string] {
    mut head = ['---' $"role: ($role)" $"desc: ($desc)"]
    if $internal { $head = ($head | append 'internal: true') }
    if ($pipeline | is-not-empty) {
        $head = ($head | append 'pipeline:')
        for p in $pipeline { $head = ($head | append $"  - ($p)") }
    }
    $head = ($head | append '---' '')
    ($head | append $body | str join "\n")
}

const valid_body = "## task\n\n### is\n\nx\n\n## output\n\n**交付：** x\n\n### template\n\n```markdown\nx\n```\n"

# split / parse frontmatter
let f = (split-frontmatter "---\nrole: atom\ndesc: x\n---\n\n## task\n")
assert equal $f.frontmatter_lines 4
assert equal $f.body "\n## task\n"

let bom = (split-frontmatter "\u{feff}---\nrole: atom\ndesc: x\n---\n\nbody")
assert equal $bom.frontmatter_lines 4

let block = (parse-frontmatter "role: composite\ndesc: |\n  step one\n  ---\n  step two\npipeline:\n  - b")
assert equal $block.role 'composite'
assert equal $block.desc "step one\n---\nstep two"
assert equal $block.pipeline ['b']
assert equal $block.unknown_keys []

let unknown = (parse-frontmatter "role: atom\nstatus: draft")
assert equal $unknown.unknown_keys ['status']

let missing = (try { split-frontmatter "  ---\nrole: atom\n---\n" } catch {|e| $e.msg})
assert ($missing | str contains 'missing frontmatter')
let unclosed = (try { split-frontmatter "---\nrole: atom\n  ---\n" } catch {|e| $e.msg})
assert ($unclosed | str contains 'unclosed frontmatter')

# stems
assert equal (prompt-stem '/x/choose.md') 'choose'
assert equal (prompt-stem '/x/.hidden.md') ''
assert equal (prompt-stem '/x/.hidden') ''
assert equal (prompt-list-name '/x/.internal.md') '.internal'
assert equal (prompt-list-name '/x/a.b.md') 'a.b'

# skipHidden
assert (skip-hidden 'repo/.TableCate.md')
assert (skip-hidden '.hidden.md')
assert (not (skip-hidden 'analysis/brk.md'))
assert (not (skip-hidden 'repo/vs.md'))

# markdown analysis
let info = (analyze-markdown "## A\n\n    # four spaces\n\t# tab\n")
assert equal ($info.h1 | length) 0
let fence = (analyze-markdown "    ```\n# real heading\n    ```\n")
assert equal ($fence.h1 | length) 1
assert equal ($fence.h1.0?.line) 2
assert equal ($fence.fence_issues | length) 0
let off = (analyze-markdown-from "## A\n\n# B\n" 4)
assert equal ($off.h1.0?.line) 7
let unclosed_fence = (analyze-markdown-from "```text\nx\n" 4)
assert (($unclosed_fence.fence_issues.0?) | str contains 'line 5')

with-temp-dir {|dir|
    write-file ($dir | path join 'choose.md') (sample-prompt 'atom' 'Grill me' [] false valid_body)
    write-file ($dir | path join 'comp.md') (sample-prompt 'composite' 'x' ['a' 'b'] false valid_body)
    write-file ($dir | path join '.hidden.md') (sample-prompt 'atom' 'hidden' [] false valid_body)
    mkdir ($dir | path join 'sub')
    write-file ($dir | path join 'sub' 'd.md') (sample-prompt 'atom' 'd' [] false valid_body)
    write-file ($dir | path join 'b.yaml') 'not collected'

    let loaded = (try-load-prompt ($dir | path join 'choose.md'))
    assert $loaded.ok
    assert equal $loaded.prompt.name 'choose'
    assert equal $loaded.prompt.role 'atom'
    assert equal $loaded.prompt.desc 'Grill me'

    let loaded_comp = (try-load-prompt ($dir | path join 'comp.md'))
    assert equal $loaded_comp.prompt.pipeline ['a' 'b']

    let collected = (collect-markdown $dir)
    assert equal ($collected | length) 4
    assert (($collected.0?) | str ends-with '.hidden.md')
    assert (($collected.3?) | str ends-with 'sub/d.md')

    let r_hidden = (resolve-prompt $dir 'hidden')
    assert (not $r_hidden.ok)
    let r = (resolve-prompt $dir 'choose')
    assert $r.ok
    assert equal $r.rel 'choose'
    assert equal $r.path ($dir | path join 'choose.md')

    let names = (available-names $dir)
    assert equal $names ['choose' 'comp' 'd']

    let idx = (index-dir $dir)
    assert equal ($idx.entries | length) 4
    assert equal ($idx.skipped | length) 0
    assert equal ($idx.duplicates | length) 0
}

with-temp-dir {|dir|
    write-file ($dir | path join 'a.md') (sample-prompt 'atom' 'x' [] false valid_body)
    mkdir ($dir | path join 'zzz')
    write-file ($dir | path join 'zzz' 'a.md') (sample-prompt 'atom' 'shadow' [] false valid_body)
    let idx = (index-dir $dir)
    assert equal ($idx.duplicates | length) 1
    assert equal ($idx.duplicates.0?.name) 'a'
    assert (($idx.duplicates.0?.winner) | str ends-with '/a.md')
    assert (($idx.duplicates.0?.shadowed) | str ends-with '/zzz/a.md')
    let r = (resolve-prompt $dir 'a')
    assert equal $r.path ($dir | path join 'a.md')
}

with-temp-dir {|dir|
    write-file ($dir | path join 'bad.md') '# no frontmatter\n'
    let bad = (try-load-prompt ($dir | path join 'bad.md'))
    assert (not $bad.ok)
    assert ($bad.err | str contains 'missing frontmatter')
}

print 'prompt-test: ok'
