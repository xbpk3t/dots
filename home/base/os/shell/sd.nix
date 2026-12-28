{ config, lib, ... }:
let
  cfg = config.modules.os.shell.replace;
in
{
  programs.zsh.initContent = lib.mkIf cfg.enable (
    lib.mkAfter ''
      replace() {
        emulate -L zsh

        if (( $# == 0 )); then
          print -u2 'usage: replace <pattern> [replacement]'
          print -u2 '  replace <pattern>               # 预览命中文件，不改'
          print -u2 '  replace <pattern> <replacement> # 替换（正则；字面量用 sd -F）'
          return 1
        fi

        if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
          print -u2 'replace: not inside a git work tree'
          return 1
        fi

        local pattern=$1
        local files
        # 依赖 zsh：$(...) 保留 NUL；bash 会丢弃 NUL 并把多文件名粘接成一个。
        files=$(git grep -lz -E -e "$pattern" 2>/dev/null)
        if [[ -z $files ]]; then
          print -u2 "replace: no git-tracked file matches: $pattern"
          return 0
        fi

        if (( $# == 1 )); then
          print -rn -- "$files" | tr '\0' '\n'
          return 0
        fi

        print -rn -- "$files" | xargs -0 sd -- "$pattern" "$2"
      }
    ''
  );
}
