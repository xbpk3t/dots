#!/usr/bin/env nu

use ../base/mod.nu *

# Resolve stack directories for a terramate tag.
def tag-stacks [repo: path, tag: string]: nothing -> list<string> {
    let res = (run-checked ['terramate' 'list' '--tags' $tag] --cwd $repo)
    $res.stdout
    | lines
    | each {|line| $line | str trim }
    | where ($it | is-not-empty)
}

# Resolve terranix.nix sources from --stack, --tag, or all stacks.
def resolve-srcs [repo: path, stack: path, tag: string]: nothing -> list<string> {
    if ($stack | is-not-empty) {
        let src = (assert-under $repo ($repo | path join $stack 'terranix.nix'))
        [ (assert-file $src --label 'terranix.nix') ]
    } else if ($tag | is-not-empty) {
        let srcs = (
            tag-stacks $repo $tag
            | each {|dir|
                let src = (assert-under $repo ($repo | path join $dir 'terranix.nix'))
                if ($src | path exists) { $src } else { null }
            }
            | compact
        )
        if ($srcs | is-empty) {
            fail $"TAG 下没有 terranix stack：($tag)"
        }
        $srcs
    } else {
        glob-files ($repo | path join 'infra/stacks') 'terranix.nix'
    }
}

# Generate generated.tf.json for one terranix source file.
def generate-src [repo: path, src: string, --dry-run]: nothing -> nothing {
    let out = ($src | path dirname | path join 'generated.tf.json')
    let terranix_argv = ['nix' 'develop' '.#infra' '--command' 'terranix' '--with-nulls' $src]
    let jq_argv = ['jq' '-S' '.']
    let tmp_template = $"($out).XXXXXX"
    if $dry_run {
        print-plan 'generate terranix stack' { src: $src, out: $out } --commands [
            (shjoin $terranix_argv)
            (shjoin $jq_argv)
            (shjoin ['mktemp' $tmp_template])
            (shjoin ['mv' '--force' $tmp_template $out])
        ] --cleanup [
            (shjoin ['rm' '--force' $tmp_template])
        ]
        return
    }
    let raw = (run-checked $terranix_argv --cwd $repo)
    let formatted = (run-checked $jq_argv --stdin $raw.stdout)
    let tmp = ((run-checked ['mktemp' $tmp_template]).stdout | str trim)
    try {
        $formatted.stdout | save --force --raw $tmp
        mv --force $tmp $out
    } catch {|err|
        let safe_tmp = (try { assert-under ($out | path dirname) $tmp } catch { null })
        if ($safe_tmp != null) and ($safe_tmp | path exists) and (($safe_tmp | path type) == 'file') {
            rm --force $safe_tmp
        }
        fail $"生成 ($src) 失败：($err.msg)"
    }
}

# Generate generated.tf.json for one stack, one tag, or all stacks.
def main [
    --stack: string = '' # Stack path relative to repo root.
    --tag: string = '' # Terramate tag selecting stacks.
    --dry-run # Print planned commands without generating files.
]: nothing -> nothing {
    let repo = (find-repo-root)
    let srcs = (resolve-srcs $repo $stack $tag)
    for src in $srcs {
        print $'==> ($src)'
        generate-src $repo $src --dry-run=$dry_run
    }
}
