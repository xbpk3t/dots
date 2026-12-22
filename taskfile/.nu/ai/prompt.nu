# zzz prompt parsing, directory indexing, and routing.
#
# Mirrors docs-alfred cmd/skx/internal/skx/prompt.go: markdown prompts carry
# YAML frontmatter; routing name is the file stem; dot-segments and
# `internal: true` files are cross-ref targets, not routable entries.

use ../base/mod.nu [fail err-msg]


export def body-char-warn [] { 3000 }

def trim-right-ws [s: string] {
    $s | str replace -r '[ \t]+$' ''
}

def parse-scalar [s: string] {
    let t = ($s | str trim)
    let n = ($t | str length -c)
    if $n >= 2 {
        let first = ($t | str substring 0..<1)
        let last = ($t | str substring ($n - 1)..<($n))
        if ($first == '"' and $last == '"') or ($first == "'" and $last == "'") {
            return ($t | str substring 1..<($n - 1))
        }
    }
    $t
}

# File stem without the final extension. Hidden files keep their leading dot
# here (catalog names); prompt-stem returns "" for them.
export def prompt-list-name [path: string] {
    let base = ($path | path basename)
    $base | str replace -r '\.[^.]*$' ''
}

# Routing name: base file name without extension; hidden files return "".
export def prompt-stem [path: string] {
    let name = (prompt-list-name $path)
    if ($name | str starts-with '.') { '' } else { $name }
}

export def split-frontmatter [content: string] {
    let norm0 = ($content | str replace -a "\r\n" "\n")
    let norm = ($norm0 | str replace -r '^\u{feff}' '')
    let lines = ($norm | split row "\n")
    if (($lines | length) == 0) {
        fail 'missing frontmatter: first line must be ---'
    }
    if ((trim-right-ws ($lines.0?)) != '---') {
        fail 'missing frontmatter: first line must be ---'
    }
    mut end = -1
    mut i = 1
    while $i < ($lines | length) {
        if ((trim-right-ws ($lines | get $i)) == '---') {
            $end = $i
            break
        }
        $i = $i + 1
    }
    if $end < 0 {
        fail 'unclosed frontmatter'
    }
    let fm = ($lines | slice 1..<$end | str join "\n")
    let body = if ($end + 1) >= ($lines | length) {
        ''
    } else {
        $lines | slice ($end + 1).. | str join "\n"
    }
    { fm: $fm, body: $body, frontmatter_lines: ($end + 1) }
}

export def parse-frontmatter [fm: string] {
    let lines = ($fm | split row "\n")
    mut role = ''
    mut desc = ''
    mut pipeline = []
    mut internal = false
    mut unknown = []

    mut i = 0
    while $i < ($lines | length) {
        let line = ($lines | get $i)
        $i = $i + 1
        let trimmed = ($line | str trim)
        if $trimmed == '' or ($trimmed | str starts-with '#') {
            continue
        }
        if ($line | str starts-with ' ') or ($line | str starts-with "\t") {
            continue
        }
        let parsed = ($line | parse --regex '^(?<key>[A-Za-z0-9_-]+):(?<rest>.*)$')
        if ($parsed | is-empty) {
            continue
        }
        let key = ($parsed.0?.key)
        let rest = ($parsed.0?.rest | str trim)

        match $key {
            'role' => {
                $role = (parse-scalar $rest)
            }
            'desc' => {
                if ($rest in ['|' '|-' '|+' '>' '>-' '>+']) {
                    mut block = []
                    mut j = $i
                    while $j < ($lines | length) {
                        let l = ($lines | get $j)
                        let blank = (($l | str trim) == '')
                        if not $blank and ((leading-indent-width $l) == 0) {
                            break
                        }
                        $block = ($block | append $l)
                        $j = $j + 1
                    }
                    $i = $j
                    let stripped = if ($block | is-empty) {
                        ''
                    } else {
                        let first_nonempty = ($block | where {|l| ($l | str trim) != '' } | first | default '')
                        let indent = (leading-indent-width $first_nonempty)
                        let cleaned = ($block | each {|l|
                            let n = ($l | str length -c)
                            if $n <= $indent { '' } else { $l | str substring $indent.. }
                        })
                        if ($rest | str starts-with '>') {
                            $cleaned | str join ' '
                        } else {
                            $cleaned | str join "\n"
                        }
                    }
                    $desc = ($stripped | str trim --right)
                } else {
                    $desc = (parse-scalar $rest)
                }
            }
            'internal' => {
                $internal = (($rest | str lowercase) == 'true')
            }
            'pipeline' => {
                if ($rest | str starts-with '[') {
                    let inner = ($rest | str replace -r '^\[(.*)\]$' '$1' | str trim)
                    if $inner == '' {
                        $pipeline = []
                    } else {
                        $pipeline = ($inner | split row ',' | each {|x| parse-scalar $x })
                    }
                } else {
                    mut items = []
                    mut j = $i
                    while $j < ($lines | length) {
                        let l = ($lines | get $j)
                        let t = ($l | str trim)
                        if $t == '' {
                            $j = $j + 1
                            continue
                        }
                        if ($l | str starts-with ' ') or ($l | str starts-with "\t") {
                            if $t == '-' {
                                $items = ($items | append '')
                            } else if ($t | str starts-with '- ') {
                                let item = ($t | str replace -r '^-\s*' '' | str trim)
                                $items = ($items | append (parse-scalar $item))
                            }
                            $j = $j + 1
                        } else {
                            break
                        }
                    }
                    $i = $j
                    $pipeline = $items
                }
            }
            _ => {
                if not ($key in $unknown) {
                    $unknown = ($unknown | append $key)
                }
            }
        }
    }

    {
        role: $role
        desc: $desc
        pipeline: $pipeline
        internal: $internal
        unknown_keys: ($unknown | sort)
    }
}

export def leading-indent-width [line: string] {
    mut col = 0
    for c in ($line | split chars) {
        if $c == ' ' {
            $col = $col + 1
        } else if $c == "\t" {
            $col = $col + (4 - ($col mod 4))
        } else {
            break
        }
    }
    $col
}

export def try-load-prompt [path: string] {
    let raw = (try {
        open --raw $path
    } catch {|e|
        let msg = (err-msg $e)
        return { ok: false, prompt: null, err: $"read: ($msg)" }
    })
    let split = (try {
        split-frontmatter $raw
    } catch {|e|
        let msg = (err-msg $e)
        return { ok: false, prompt: null, err: $msg }
    })
    let fm = (try {
        parse-frontmatter $split.fm
    } catch {|e|
        let msg = (err-msg $e)
        return { ok: false, prompt: null, err: $"parse frontmatter: ($msg)" }
    })
    {
        ok: true
        prompt: {
            path: $path
            name: (prompt-stem $path)
            role: $fm.role
            desc: $fm.desc
            body: $split.body
            pipeline: $fm.pipeline
            unknown_keys: $fm.unknown_keys
            frontmatter_lines: $split.frontmatter_lines
            internal: $fm.internal
        }
        err: ''
    }
}

def walk-md [dir: string] {
    let entries = (try { ls -a $dir } catch {|e| error make {msg: $"walk ($dir): ($e.msg? | default ($e | into string))"} })
    $entries | each {|e|
        if $e.type == 'dir' {
            walk-md $e.name
        } else if (($e.name | str lowercase | str ends-with '.md')) {
            [$e.name]
        } else {
            []
        }
    } | flatten
}

export def collect-markdown [dir: string] {
    let expanded = ($dir | path expand --no-symlink)
    if not ($expanded | path exists) {
        fail $"walk ($dir): no such file or directory"
    }
    walk-md $expanded | sort
}

export def skip-hidden [rel: string] {
    $rel | split row '/' | any {|seg|
        ($seg | str starts-with '.') and ($seg != '.') and ($seg != '..')
    }
}

export def index-dir [dir: string] {
    let expanded = ($dir | path expand --no-symlink)
    let files = (collect-markdown $expanded)
    mut entries = []
    mut routable = {}
    mut skipped = []
    mut duplicates = []

    for f in $files {
        let rel = ($f | path relative-to $expanded)
        let loaded = (try-load-prompt $f)
        let is_internal = if $loaded.ok { $loaded.prompt.internal } else { false }
        let hidden = ((skip-hidden $rel) or $is_internal)
        $entries = ($entries | append {
            path: $f
            prompt: (if $loaded.ok { $loaded.prompt } else { null })
            err: $loaded.err
        })
        if $hidden {
            continue
        }
        if not $loaded.ok {
            $skipped = ($skipped | append $f)
            continue
        }
        let name = $loaded.prompt.name
        let prev = ($routable | get -o $name)
        if $prev != null {
            $duplicates = ($duplicates | append {
                name: $name
                winner: $prev.path
                shadowed: $f
            })
            continue
        }
        $routable = ($routable | upsert $name $loaded.prompt)
    }

    {
        entries: $entries
        routable: $routable
        skipped: $skipped
        duplicates: $duplicates
    }
}

export def resolve-prompt [dir: string, name: string] {
    let expanded = ($dir | path expand --no-symlink)
    let idx = (index-dir $expanded)
    let p = ($idx.routable | get -o $name)
    if $p == null {
        return { ok: false, rel: '', path: '' }
    }
    let rel = ($p.path | path relative-to $expanded | str replace -r '\.[^.]*$' '')
    { ok: true, rel: $rel, path: $p.path }
}

export def available-names [dir: string] {
    let idx = (index-dir $dir)
    $idx.routable | columns | sort
}

export def list-prompts [dir: string] {
    let expanded = ($dir | path expand --no-symlink)
    let files = (collect-markdown $expanded)
    mut out = []
    for f in $files {
        let loaded = (try-load-prompt $f)
        if not $loaded.ok {
            fail $"($f): ($loaded.err)"
        }
        let p = $loaded.prompt
        $out = ($out | append {
            name: (prompt-list-name $f)
            path: $f
            role: $p.role
            desc: $p.desc
            internal: $p.internal
            pipeline: $p.pipeline
        })
    }
    $out | sort-by {|r| $"($r.name)\t($r.path)"}
}

export def heading-at [line: string, line_no: int] {
    if (leading-indent-width $line) >= 4 {
        return { ok: false, level: 0, text: '', line: $line_no }
    }
    let t = ($line | str replace -r '^[ \t]+' '')
    let m = ($t | parse --regex '^(?<hashes>#{1,6}) (?<text>.*)$')
    if ($m | is-empty) {
        return { ok: false, level: 0, text: '', line: $line_no }
    }
    let hashes = ($m.0?.hashes)
    let text = ($m.0?.text | str trim)
    { ok: true, level: ($hashes | str length -c), text: $text, line: $line_no }
}

def fence-line [line: string] {
    if (leading-indent-width $line) >= 4 {
        return { ok: false, text: '' }
    }
    { ok: true, text: ($line | str replace -r '^[ \t]+' '') }
}

def opening-fence [t: string] {
    let chars = ($t | split chars)
    if ($chars | length) < 3 {
        return { ok: false, char: '', len: 0 }
    }
    let c = ($chars.0?)
    if $c != '`' and $c != '~' {
        return { ok: false, char: '', len: 0 }
    }
    mut n = 0
    while $n < ($chars | length) and ($chars | get $n) == $c {
        $n = $n + 1
    }
    if $n < 3 {
        return { ok: false, char: '', len: 0 }
    }
    { ok: true, char: $c, len: $n }
}

def is-closing-fence [t: string, c: string, n: int] {
    let chars = ($t | split chars)
    mut m = 0
    while $m < ($chars | length) and ($chars | get $m) == $c {
        $m = $m + 1
    }
    if $m < $n {
        return false
    }
    let rest = ($chars | skip $m | str join '')
    ($rest | str trim) == ''
}

def fence-name [c: string] {
    if $c == '~' { '~~~' } else { '```' }
}

export def analyze-markdown-from [body: string, line_offset: int] {
    let lines = ($body | split row "\n")
    mut fence_char = ''
    mut fence_len = 0
    mut fence_start = 0
    mut h2_seen = {}
    mut h2_name = ''
    mut h2_set = false
    mut h2_content = false
    mut outline = []
    mut h1 = []
    mut duplicate_h2 = []
    mut empty_h2 = []
    mut fence_issues = []

    mut i = 0
    while $i < ($lines | length) {
        let line = ($lines | get $i)
        let line_no = $i + 1 + $line_offset

        if $fence_len > 0 {
            let fl = (fence-line $line)
            if $fl.ok and (is-closing-fence $fl.text $fence_char $fence_len) {
                $fence_len = 0
            }
            $i = $i + 1
            continue
        }

        let fl = (fence-line $line)
        if $fl.ok {
            let of = (opening-fence $fl.text)
            if $of.ok {
                $fence_char = $of.char
                $fence_len = $of.len
                $fence_start = $line_no
                if $h2_set {
                    $h2_content = true
                }
                $i = $i + 1
                continue
            }
        }

        let h = (heading-at $line $line_no)
        if $h.ok {
            $outline = ($outline | append { text: $h.text, line: $h.line, level: $h.level })
            if $h.level == 1 {
                $h1 = ($h1 | append { line: $h.line, text: $h.text, level: $h.level })
            } else if $h.level == 2 {
                if $h2_set and not $h2_content {
                    $empty_h2 = ($empty_h2 | append $h2_name)
                }
                let prev = ($h2_seen | get -o $h.text | default 0)
                let cnt = $prev + 1
                $h2_seen = ($h2_seen | upsert $h.text $cnt)
                if $cnt == 2 {
                    $duplicate_h2 = ($duplicate_h2 | append $h.text)
                }
                $h2_name = $h.text
                $h2_set = true
                $h2_content = false
            }
            $i = $i + 1
            continue
        }

        if (($line | str trim) != '') and $h2_set {
            $h2_content = true
        }
        $i = $i + 1
    }

    if $h2_set and not $h2_content {
        $empty_h2 = ($empty_h2 | append $h2_name)
    }
    if $fence_len > 0 {
        $fence_issues = ($fence_issues | append $"unclosed (fence-name $fence_char) fence opened at line ($fence_start)")
    }

    {
        h1: $h1
        outline: $outline
        duplicate_h2: ($duplicate_h2 | sort)
        empty_h2: ($empty_h2 | sort)
        fence_issues: $fence_issues
        chars: ($body | str length -c)
    }
}

export def analyze-markdown [body: string] {
    analyze-markdown-from $body 0
}
