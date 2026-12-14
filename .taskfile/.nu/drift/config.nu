use ../base/mod.nu *

# Resolve a config-file entry's text.
# `.nix` sources are evaluated as a raw string (e.g. a Nix file returning YAML);
# other sources are read as files. Returns "" when the source is missing.
export def config-text [root: path, entry: record]: nothing -> string {
    let source = ($entry | get -o source | default "")
    if ($source | is-empty) {
        return ""
    }
    let path = ($root | path join $source)
    if ($source | str ends-with ".nix") {
        let res = (run-capture ['nix' 'eval' '--raw' '--file' ($path | into string)])
        if $res.exit_code != 0 {
            return ""
        }
        $res.stdout
    } else {
        if not ($path | path exists) {
            return ""
        }
        open --raw $path
    }
}
