use ../base/mod.nu *

# Resolve a config-file entry's text.
# `.nix` sources are evaluated as a raw string (e.g. a Nix file returning YAML);
# other sources are read as files. Returns a record so callers can surface the
# reason instead of silently degrading to unknown.
export def config-text [root: path, entry: record]: nothing -> record {
    let source = ($entry | get -o source | default "")
    if ($source | is-empty) {
        return { ok: false, text: "", error: "source missing" }
    }

    let base = ($root | path expand)
    let path = ($base | path join $source | path expand)
    if not ($path == $base or ($path | str starts-with $"($base)/")) {
        return { ok: false, text: "", error: $"source escapes repo: ($source)" }
    }

    if ($source | str ends-with ".nix") {
        let res = (run-capture ['nix' 'eval' '--impure' '--raw' '--file' ($path | into string)])
        if $res.exit_code != 0 {
            return { ok: false, text: "", error: ($res.stderr | str trim) }
        }
        { ok: true, text: $res.stdout, error: "" }
    } else {
        if not ($path | path exists) {
            return { ok: false, text: "", error: "source missing" }
        }
        { ok: true, text: (open --raw $path), error: "" }
    }
}
