use ../base/mod.nu *
use ./config.nu [config-text]

# 下载 schema。默认只允许 https；测试用 --allow-file 显式放行 file://。
export def fetch-schema [url: string, out: path, --allow-file]: nothing -> record {
    let is_https = ($url | str starts-with "https://")
    let is_file = ($allow_file and ($url | str starts-with "file://"))
    if not ($is_https or $is_file) {
        return { ok: false, stderr: "unsupported schema url (https only)" }
    }
    let proto = if $is_file { "=https,file" } else { "=https" }
    let res = (run-capture [
        'curl'
        '-fsSL'
        '--proto'
        $proto
        '--proto-redir'
        $proto
        '--max-time'
        '20'
        '-o'
        ($out | into string)
        $url
    ])
    {
        ok: ($res.exit_code == 0)
        stderr: ($res.stderr | str trim)
    }
}

# schema 是否严格（未知键会报错）。宽松 schema 只把 type/enum 错误当信号。
export def schema-strict [schema_path: path]: nothing -> bool {
    try {
        let value = (open $schema_path | get -o additionalProperties)
        $value == false
    } catch {
        false
    }
}

# 调用外部 validator。默认 check-jsonschema；不存在时返回 127，不 panic。
export def validate-file [
    schema_path: path
    config_path: path
    --validator: string = "check-jsonschema"
]: nothing -> record {
    if (which $validator | is-empty) {
        return {
            exit_code: 127
            stdout: ""
            stderr: $"validator not found: ($validator)"
        }
    }
    let res = (run-capture ([
        $validator
        '--schemafile'
        ($schema_path | into string)
        ($config_path | into string)
    ]))
    {
        exit_code: $res.exit_code
        stdout: $res.stdout
        stderr: $res.stderr
    }
}

# B2 findings：有 schema 的 config-file 条目。
export def schema-findings [
    root: path
    inventory: record
    --validator: string = "check-jsonschema"
    --allow-file
]: nothing -> list<record> {
    with-temp-dir {|dir|
        $inventory
        | transpose id entry
        | where {|row| $row.entry.kind == "config-file" and ($row.entry | get -o schema) != null }
        | each {|row|
            let entry = $row.entry
            let schema_path = ($dir | path join $"($row.id).schema.json")
            let fetched = (
                if $allow_file {
                    fetch-schema $entry.schema.url $schema_path --allow-file
                } else {
                    fetch-schema $entry.schema.url $schema_path
                }
            )
            let base = {
                id: $"b:schema:($row.id)"
                category: "B"
                subject: $entry.subject
                track: $entry.track
                source: $entry.source
                coverage: "schema"
            }

            if not $fetched.ok {
                return ($base | merge {
                    status: "unknown"
                    detail: $"schema fetch failed: ($fetched.stderr)"
                    evidence: {
                        url: $entry.schema.url
                        error: "schema-fetch-failed"
                        stderr: $fetched.stderr
                    }
                })
            }

            let config = (config-text $root $entry)
            if not $config.ok {
                return ($base | merge {
                    status: "unknown"
                    detail: $"config source: ($config.error)"
                    evidence: {
                        url: $entry.schema.url
                        error: "config-missing"
                    }
                })
            }
            let config_path = ($dir | path join $"($row.id).config.yaml")
            $config.text | save --force $config_path

            let result = (validate-file $schema_path $config_path --validator $validator)
            let strict = (schema-strict $schema_path)
            let status = (
                if $result.exit_code == 0 {
                    "pass"
                } else if $result.exit_code == 1 {
                    if $strict { "fail" } else { "loose" }
                } else {
                    "unknown"
                }
            )
            let detail = (
                if $status == "pass" {
                    "schema ok"
                } else if $status == "fail" {
                    "schema validation failed"
                } else if $status == "loose" {
                    "schema validation failed on non-strict schema; review"
                } else {
                    ($result.stderr | str trim)
                }
            )
            $base
            | merge {
                status: $status
                detail: $detail
                evidence: {
                    url: $entry.schema.url
                    strict: $strict
                    stderr: ($result.stderr | str trim)
                }
            }
        }
    }
}
