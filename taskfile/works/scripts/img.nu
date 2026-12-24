#!/usr/bin/env nu

use ../../.nu/mod.nu [assert-dir fail glob-files print-plan run-checked shjoin]

const DEFAULT_WEBP_QUALITY = 85

def normalize-root [root: string]: nothing -> string {
    let root_abs = (assert-dir $root --label '--root')

    if $root_abs == '/' {
        fail 'refusing to operate on /; pass a narrower --root'
    }

    $root_abs
}

def validate-quality [quality: int]: nothing -> int {
    if $quality < 0 or $quality > 100 {
        fail $'quality must be between 0 and 100, got ($quality)'
    }
    $quality
}

def collect-files [root_abs: path, ...patterns: string]: nothing -> list<string> {
    glob-files $root_abs ...$patterns
}

def build-output-path [file_path: string, target_ext: string]: nothing -> string {
    let parsed = ($file_path | path parse)
    $parsed.parent | path join $'($parsed.stem).($target_ext)'
}

def resolve-output [file_path: string, target_ext: string]: nothing -> record {
    let output_path = (build-output-path $file_path $target_ext)
    {
        source: $file_path
        output: $output_path
        exists: ($output_path | path exists)
    }
}

def remove-source-if-needed [source_path: path, output_path: path, --keep-source]: nothing -> nothing {
    if (not $keep_source) and ($output_path | path exists) {
        try {
            rm $source_path
        } catch {|err|
            fail $'failed to remove source ($source_path): ($err.msg)'
        }
    }
}

def convert-jpg-to-png-file [file_path: string, keep_source: bool, dry_run: bool]: nothing -> nothing {
    let mapping = (resolve-output $file_path 'png')
    let output_path = $mapping.output

    if $mapping.exists {
        print $'skip: ($output_path)'
    } else {
        let cleanup = if $keep_source { [] } else { [ (shjoin ['rm' $file_path]) ] }
        if $dry_run {
            print-plan 'convert-jpg-to-png' {
                source: $mapping.source
                output: $output_path
            } --commands [(shjoin ['magick' $file_path $output_path])] --cleanup $cleanup
        } else {
            run-checked ['magick' $file_path $output_path]
            remove-source-if-needed $file_path $output_path --keep-source=$keep_source
            print $'ok: ($file_path) -> ($output_path)'
        }
    }
}

def convert-to-webp-file [
    file_path: string
    keep_source: bool
    dry_run: bool
    --quality (-q): int = $DEFAULT_WEBP_QUALITY
]: nothing -> nothing {
    let mapping = (resolve-output $file_path 'webp')
    let output_path = $mapping.output

    if $mapping.exists {
        print $'skip: ($output_path)'
    } else {
        let command = ['cwebp' '-q' ($quality | into string) $file_path '-o' $output_path]
        let cleanup = if $keep_source { [] } else { [ (shjoin ['rm' $file_path]) ] }
        if $dry_run {
            print-plan 'convert-to-webp' {
                source: $mapping.source
                output: $output_path
                quality: $quality
            } --commands [(shjoin $command)] --cleanup $cleanup
        } else {
            run-checked $command
            remove-source-if-needed $file_path $output_path --keep-source=$keep_source
            print $'ok: ($file_path) -> ($output_path)'
        }
    }
}

def "main jpg2png" [
    --root (-r): string = '.'
    --keep-source (-k)
    --dry-run
]: nothing -> nothing {
    let root_abs = (normalize-root $root)
    let files = (collect-files $root_abs '*.jpg' '*.JPG' '*.jpeg' '*.JPEG')

    if ($files | is-empty) {
        print $'No jpg/jpeg files found under ($root_abs)'
    } else {
        $files | each {|file_path|
            convert-jpg-to-png-file $file_path $keep_source $dry_run
        } | ignore
    }
}

def "main webp" [
    --root (-r): string = '.'
    --quality (-q): int = $DEFAULT_WEBP_QUALITY
    --keep-source (-k)
    --dry-run
]: nothing -> nothing {
    let root_abs = (normalize-root $root)
    let checked_quality = (validate-quality $quality)
    let files = (
        collect-files $root_abs '*.jpg' '*.JPG' '*.jpeg' '*.JPEG' '*.png' '*.PNG'
    )

    if ($files | is-empty) {
        print $'No jpg/jpeg/png files found under ($root_abs)'
    } else {
        $files | each {|file_path|
            convert-to-webp-file $file_path $keep_source $dry_run --quality=$checked_quality
        } | ignore
    }
}

def main []: nothing -> nothing {
    print 'Usage: img.nu <jpg2png|webp> [--root <dir>] [--quality <0-100>] [--keep-source] [--dry-run]'
}
