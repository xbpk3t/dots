{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.os.stray-bins;

  defaultDirs = [
    ".local/bin"
    "go/bin"
    ".cargo/bin"
    ".bun/bin"
  ];

  stateFile = "${config.xdg.stateHome}/stray-bins.json";
in
{
  options.modules.os.stray-bins = {
    enable = lib.mkEnableOption "stray-bins drift audit (one-line summary + JSON report)";

    dirs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = defaultDirs;
      description = ''
        Directories to scan, relative to $HOME. Non-existent dirs are skipped
        silently — a host without ~/go/bin is normal, not an error.
      '';
    };

    knownBins = lib.mkOption {
      type = lib.types.attrsOf (lib.types.listOf lib.types.str);
      default = { };
      example = {
        ".local/bin" = [
          "claude"
          "uv"
        ];
      };
      description = ''
        Per-directory allowlist of binaries expected to be there. Anything not
        listed is reported as a stray. Keep this for things you install by hand
        on purpose.
      '';
    };

    ignoreGlobs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "terraform-provider-*" ];
      description = ''
        Glob patterns for strays you know about but are not dealing with yet.
        They still appear in the JSON (with "ignored": true) so the record stays
        honest, but they are excluded from the summary count.

        Keep this separate from knownBins: knownBins means "expected", this
        means "known problem, deferred". Mixing them permanently mutes noise.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    home.activation.strayBins = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run ${
        lib.getExe (
          pkgs.writeShellApplication {
            name = "stray-bins-audit";
            runtimeInputs = [
              pkgs.coreutils
              pkgs.findutils
              pkgs.jq
            ];
            text = ''
              set +o errexit
              set -uo pipefail

              home="''${HOME:?}"
              out="${stateFile}"
              mkdir -p "$(dirname "$out")" || exit 0

              known=${lib.escapeShellArg (builtins.toJSON cfg.knownBins)}
              ignore=${lib.escapeShellArg (builtins.toJSON cfg.ignoreGlobs)}

              report=$(
                for dir in ${lib.escapeShellArgs cfg.dirs}; do
                  abs="$home/$dir"
                  [ -d "$abs" ] || continue

                  known_here=()
                  while IFS= read -r k; do
                    [ -n "$k" ] && known_here+=("$k")
                  done < <(jq -r --arg d "$dir" '.[$d] // [] | .[]' <<<"$known")
                  ignore_here=()
                  while IFS= read -r pat; do
                    [ -n "$pat" ] && ignore_here+=("$pat")
                  done < <(jq -r '.[]' <<<"$ignore")

                  find "$abs" -maxdepth 1 -mindepth 1 \( -type f -o -type l \) 2>/dev/null |
                  while IFS= read -r path; do
                    name=$(basename "$path")
                    if [ -L "$path" ]; then
                      target=$(readlink -f "$path" 2>/dev/null || true)
                      if [ -e "$path" ]; then kind=symlink; else kind=broken; fi
                    else
                      target=""
                      kind="file"
                    fi

                    whitelisted=false
                    for k in "''${known_here[@]}"; do
                      if [ "$k" = "$name" ]; then whitelisted=true; break; fi
                    done
                    [ "$whitelisted" = true ] && continue

                    ignored="false"
                    for pat in "''${ignore_here[@]}"; do
                      # shellcheck disable=SC2254  # 需要 glob 语义
                      case "$name" in $pat) ignored="true"; break ;; esac
                    done

                    jq -nc \
                      --arg dir "$dir" --arg name "$name" --arg kind "$kind" \
                      --arg target "$target" --argjson ignored "$ignored" \
                      '{dir:$dir,name:$name,kind:$kind,target:$target,ignored:$ignored}'
                  done
                done
              )

              jq -s '.' <<<"''${report:-}" >"$out" 2>/dev/null || printf '[]\n' >"$out"

              total=$(jq 'length' "$out")
              active=$(jq '[.[] | select(.ignored == false)] | length' "$out")

              if [ "$total" -eq 0 ]; then
                echo "stray-bins: clean"
              else
                echo "stray-bins: $active new, $((total - active)) ignored; see $out"
              fi
              exit 0
            '';
          }
        )
      }
    '';
  };
}
