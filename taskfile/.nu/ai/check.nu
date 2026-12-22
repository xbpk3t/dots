# zzz prompt contract validation.
#
# Mirrors docs-alfred cmd/skx/internal/skx/check.go: frontmatter keys, role and
# pipeline rules, dot/internal consistency, markdown structure (H1, fences,
# body budget, H2 order, H3 slots, delivery line), duplicate stems, and
# pipeline cycles.

use ./prompt.nu [body-char-warn analyze-markdown-from index-dir]
use ./graph.nu [build-graph-from-index]

def q [s: string] {
    let esc = ($s | str replace -a '"' '\"')
    $'"($esc)"'
}

def list-index [xs: list, target: any] {
    let hits = ($xs | enumerate | where {|it| $it.item == $target})
    if ($hits | is-empty) { -1 } else { $hits.0?.index }
}

def h3-allowed [section: string] {
    match $section {
        'task' => ['what' 'is' 'is not' 'input']
        'rules' => ['must' 'must not']
        'output' => ['template' 'struct' 'hint']
        _ => []
    }
}

def is-lower-heading [s: string] {
    (not ($s =~ '[A-Z]')) and ($s =~ '^[\x00-\x7F]*$')
}

def numbered-heading [s: string] {
    $s =~ '^[0-9]+[.)]'
}

def has-heading [headings: list, text: string] {
    not (($headings | where {|h| $h.text == $text}) | is-empty)
}

def output-has-delivery [p: record, out_line: int, outline: list] {
    let body_lines = ($p.body | split row "\n")
    let start = ($out_line - $p.frontmatter_lines - 1)
    if $start < 0 or $start >= ($body_lines | length) {
        return false
    }
    mut end = ($body_lines | length)
    for h in $outline {
        if ($h.level == 2) and ($h.line > $out_line) {
            $end = ($h.line - $p.frontmatter_lines - 1)
            break
        }
    }
    if $end > ($body_lines | length) {
        $end = ($body_lines | length)
    }
    if $end <= $start {
        return false
    }
    let chunk = ($body_lines | slice $start..<($end) | str join "\n")
    $chunk | str contains '**交付：**'
}

def check-schema [p: record, md: record] {
    let h2_order = ['task' 'rules' 'workflow' 'output']
    mut issues = []
    mut sections = {}
    mut order = []
    mut current = ''

    for h in $md.outline {
        if $h.level == 2 {
            if (list-index $h2_order $h.text) < 0 {
                $issues = ($issues | append {path: $p.path, severity: 'error', message: $"unknown H2 (q $h.text) at line ($h.line)"})
            }
            $current = $h.text
            $order = ($order | append $h.text)
            if ($sections | get -o $h.text) == null {
                $sections = ($sections | upsert $h.text {headings: [], line: $h.line})
            }
        } else if $h.level == 3 {
            if $current == '' {
                $issues = ($issues | append {path: $p.path, severity: 'error', message: $"H3 (q $h.text) at line ($h.line) appears before any H2"})
                continue
            }
            if not (is-lower-heading $h.text) {
                $issues = ($issues | append {path: $p.path, severity: 'error', message: $"heading must be lowercase English: (q $h.text) at line ($h.line)"})
            }
            let sec = ($sections | get -o $current)
            if $sec != null {
                $sections = ($sections | upsert $current {headings: ($sec.headings | append $h), line: $sec.line})
            }
        }
    }

    for required in ['task' 'output'] {
        if ($sections | get -o $required) == null {
            $issues = ($issues | append {path: $p.path, severity: 'error', message: $"missing H2 (q $required)"})
        }
    }

    mut last = -1
    for name in $order {
        let i = (list-index $h2_order $name)
        if $i < 0 { continue }
        if $i < $last {
            let line = (($sections | get -o $name) | get line)
            $issues = ($issues | append {path: $p.path, severity: 'error', message: $"H2 (q $name) out of order at line ($line)"})
        }
        $last = $i
    }

    for section in ['task' 'rules'] {
        let sec = ($sections | get -o $section)
        if $sec == null { continue }
        let allowed = (h3-allowed $section)
        let headings = $sec.headings
        for h in $headings {
            if (list-index $allowed $h.text) < 0 {
                $issues = ($issues | append {path: $p.path, severity: 'error', message: $"H3 (q $h.text) not allowed under (q $section) at line ($h.line)"})
            }
        }
        if $section == 'task' and not (has-heading $headings 'is') {
            $issues = ($issues | append {path: $p.path, severity: 'error', message: "task missing ### is"})
        }
        if $section == 'rules' and not (has-heading $headings 'must') {
            $issues = ($issues | append {path: $p.path, severity: 'error', message: "rules missing ### must"})
        }
        mut hlast = -1
        for h in $headings {
            let i = (list-index $allowed $h.text)
            if $i < 0 { continue }
            if $i <= $hlast {
                $issues = ($issues | append {path: $p.path, severity: 'error', message: $"H3 (q $h.text) out of order under (q $section) at line ($h.line)"})
            }
            $hlast = $i
        }
    }

    let wf = ($sections | get -o 'workflow')
    if $wf != null {
        let headings = $wf.headings
        for h in $headings {
            if (numbered-heading $h.text) {
                $issues = ($issues | append {path: $p.path, severity: 'error', message: $"workflow phase must be unnumbered: (q $h.text) at line ($h.line)"})
            }
        }
        let hlen = ($headings | length)
        for i in 0..<($hlen) {
            let h = ($headings | get $i)
            if $h.text == 'verify' and $i != ($hlen - 1) {
                $issues = ($issues | append {path: $p.path, severity: 'error', message: "workflow ### verify must be the last heading"})
            }
        }
    }

    let out = ($sections | get -o 'output')
    if $out != null {
        let allowed = (h3-allowed 'output')
        let headings = $out.headings
        for h in $headings {
            if (list-index $allowed $h.text) < 0 {
                $issues = ($issues | append {path: $p.path, severity: 'error', message: $"H3 (q $h.text) not allowed under (q 'output') at line ($h.line)"})
            }
        }
        let n = ($headings | where {|h| $h.text == 'template' or $h.text == 'struct'} | length)
        if $n != 1 {
            $issues = ($issues | append {path: $p.path, severity: 'error', message: "output must contain exactly one of ### template / ### struct"})
        }
        mut hlast = -1
        for h in $headings {
            let i = (list-index $allowed $h.text)
            if $i < 0 { continue }
            if $i <= $hlast {
                $issues = ($issues | append {path: $p.path, severity: 'error', message: $"H3 (q $h.text) out of order under (q 'output') at line ($h.line)"})
            }
            $hlast = $i
        }
        let hlen = ($headings | length)
        for i in 0..<($hlen) {
            let h = ($headings | get $i)
            if $h.text == 'hint' and $i != ($hlen - 1) {
                $issues = ($issues | append {path: $p.path, severity: 'error', message: "output ### hint must be last"})
            }
        }
        if not (output-has-delivery $p $out.line $md.outline) {
            $issues = ($issues | append {path: $p.path, severity: 'error', message: "output missing **交付：** line"})
        }
    }

    $issues
}

def check-markdown [p: record] {
    let md = (analyze-markdown-from $p.body $p.frontmatter_lines)
    mut issues = []
    for h in $md.h1 {
        $issues = ($issues | append {path: $p.path, severity: 'error', message: $"H1 heading at line ($h.line): (q $h.text)"})
    }
    for d in $md.duplicate_h2 {
        $issues = ($issues | append {path: $p.path, severity: 'warning', message: $"duplicate H2 (q $d)"})
    }
    for e in $md.empty_h2 {
        $issues = ($issues | append {path: $p.path, severity: 'warning', message: $"empty H2 (q $e)"})
    }
    for f in $md.fence_issues {
        $issues = ($issues | append {path: $p.path, severity: 'warning', message: $f})
    }
    let warn_limit = (body-char-warn)
    if $md.chars > $warn_limit {
        $issues = ($issues | append {path: $p.path, severity: 'warning', message: $"body ($md.chars) chars > ($warn_limit)"})
    }
    $issues = ($issues ++ (check-schema $p $md))
    $issues
}

def check-prompt [p: record, routable: record] {
    mut issues = []
    for k in ($p.unknown_keys | default []) {
        $issues = ($issues | append {path: $p.path, severity: 'error', message: $"unknown frontmatter key (q $k)"})
    }

    let base = ($p.path | path basename)
    let dot = ($base | str starts-with '.')
    if $p.internal != $dot {
        let flag = if $p.internal { 'true' } else { 'false' }
        $issues = ($issues | append {path: $p.path, severity: 'error', message: $"internal: ($flag) must match dot filename (q $base)"})
    }

    if $p.role == 'atom' {
        if (($p.pipeline | length) > 0) {
            $issues = ($issues | append {path: $p.path, severity: 'error', message: "atom must not declare pipeline"})
        }
    } else if $p.role == 'composite' {
        if ($p.pipeline | is-empty) {
            $issues = ($issues | append {path: $p.path, severity: 'error', message: "composite requires non-empty pipeline"})
        }
    } else {
        $issues = ($issues | append {path: $p.path, severity: 'error', message: $"role must be atom|composite, got (q $p.role)"})
    }

    mut seen = {}
    for dep in $p.pipeline {
        let rp = ($routable | get -o $dep)
        if $rp != null and (($rp | get -o path) == $p.path) {
            $issues = ($issues | append {path: $p.path, severity: 'error', message: "pipeline includes itself"})
        }
        if ($seen | get -o $dep) != null {
            $issues = ($issues | append {path: $p.path, severity: 'warning', message: $"duplicate pipeline entry (q $dep)"})
        }
        $seen = ($seen | upsert $dep true)
        if $rp == null {
            $issues = ($issues | append {path: $p.path, severity: 'error', message: $"pipeline target (q $dep) has no routable prompt"})
        }
    }

    $issues = ($issues ++ (check-markdown $p))
    $issues
}

export def check-dir [dir: string] {
    let idx = (index-dir $dir)
    mut issues = []
    for e in $idx.entries {
        if $e.err != '' {
            $issues = ($issues | append {path: $e.path, severity: 'error', message: $e.err})
        } else {
            $issues = ($issues ++ (check-prompt $e.prompt $idx.routable))
        }
    }
    for d in $idx.duplicates {
        let msg = $"duplicate routing name (q $d.name): ($d.winner) wins routing"
        $issues = ($issues | append {path: $d.shadowed, severity: 'warning', message: $msg})
    }
    let built = (build-graph-from-index $idx)
    for cyc in $built.graph.cycles {
        if (($cyc | length) == 2) and (($cyc.0?) == ($cyc.1?)) {
            continue
        }
        let name = ($cyc.0?)
        let target = ($idx.routable | get -o $name)
        if $target == null { continue }
        let msg = $'pipeline cycle: ($cyc | str join " → ")'
        $issues = ($issues | append {path: $target.path, severity: 'error', message: $msg})
    }
    let errors = ($issues | where {|i| $i.severity == 'error'} | length)
    let warnings = ($issues | where {|i| $i.severity == 'warning'} | length)
    let sorted = ($issues | sort-by {|i|
        let rank = if $i.severity == 'error' { '0' } else { '1' }
        $"($i.path)\u{0001}($rank)\u{0001}($i.message)"
    })
    {
        files: ($idx.entries | length)
        issues: $sorted
        errors: $errors
        warnings: $warnings
    }
}
