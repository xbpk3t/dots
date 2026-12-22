use std/assert
use ../base/mod.nu [with-temp-dir]
use ./graph.nu [build-graph]

def write-file [path: string, content: string] {
    $content | save --force $path
}

def prompt-content [role: string, pipeline: list] {
    mut head = ['---' $"role: ($role)" 'desc: x']
    if ($pipeline | is-not-empty) {
        $head = ($head | append 'pipeline:')
        for p in $pipeline { $head = ($head | append $"  - ($p)") }
    }
    $head = ($head | append '---' '')
    ($head | append "## task\n\n### is\n\nx\n\n## output\n\n**交付：** x\n\n### template\n\nx\n" | str join "\n")
}

with-temp-dir {|dir|
    write-file ($dir | path join '3w3h.md') (prompt-content 'composite' ['brk' 'diagram' 'vs'])
    write-file ($dir | path join 'brk.md') (prompt-content 'atom' [])
    write-file ($dir | path join 'diagram.md') (prompt-content 'atom' [])
    write-file ($dir | path join 'vs.md') (prompt-content 'composite' ['table2yml'])
    write-file ($dir | path join 'table2yml.md') (prompt-content 'atom' [])

    let res = (build-graph $dir)
    assert equal $res.skipped []
    assert equal $res.graph.nodes ['3w3h' 'brk' 'diagram' 'table2yml' 'vs']
    assert equal ($res.graph.edges | length) 4
    assert equal ($res.graph.edges.0?) ({from: '3w3h', to: 'brk', mode: 'serial'})
    assert equal ($res.graph.edges.3?) ({from: 'vs', to: 'table2yml', mode: 'serial'})
    assert equal $res.graph.cycles []
}

with-temp-dir {|dir|
    write-file ($dir | path join 'a.md') (prompt-content 'composite' ['b'])
    write-file ($dir | path join 'b.md') (prompt-content 'composite' ['a'])
    let res = (build-graph $dir)
    assert equal $res.graph.cycles [['a' 'b' 'a']]
}

with-temp-dir {|dir|
    write-file ($dir | path join 'a.md') (prompt-content 'composite' ['a'])
    let res = (build-graph $dir)
    assert equal $res.graph.cycles [['a' 'a']]
}

with-temp-dir {|dir|
    write-file ($dir | path join 'a.md') (prompt-content 'composite' ['hidden'])
    write-file ($dir | path join '.hidden.md') (prompt-content 'atom' [])
    let res = (build-graph $dir)
    assert equal $res.graph.nodes ['a']
    assert equal $res.graph.edges []
    assert equal $res.skipped ['a→hidden(serial)']
}

with-temp-dir {|dir|
    write-file ($dir | path join 'a.md') (prompt-content 'atom' [])
    write-file ($dir | path join 'b.md') (prompt-content 'atom' [])
    mkdir ($dir | path join 'zzz')
    write-file ($dir | path join 'zzz' 'a.md') (prompt-content 'composite' ['b'])
    let res = (build-graph $dir)
    assert equal $res.graph.nodes ['a' 'b']
    assert equal $res.graph.edges []
}

with-temp-dir {|dir|
    # three-cycle and duplicate edges dedup
    write-file ($dir | path join 'a.md') (prompt-content 'composite' ['b' 'b'])
    write-file ($dir | path join 'b.md') (prompt-content 'composite' ['c'])
    write-file ($dir | path join 'c.md') (prompt-content 'composite' ['a'])
    let res = (build-graph $dir)
    assert equal ($res.graph.edges | length) 3
    assert equal $res.graph.cycles [['a' 'b' 'c' 'a']]
}

print 'graph-test: ok'
