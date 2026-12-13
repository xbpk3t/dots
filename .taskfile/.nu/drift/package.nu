use ../base/mod.nu *
use ../nix/eval.nu [nix-eval-json]

# C 类：用本仓 overlay 的 dagu/dimcode 对比未叠加 overlay 的 nixpkgs。
# 固定 x86_64-linux：dagu 只发 linux_amd64；CI 也是 Linux。
export def package-findings [root: path, inventory: record]: nothing -> list<record> {
    let expr = '
let
  f = builtins.getFlake (toString ./.);
  system = "x86_64-linux";
  pkgs = import f.inputs.nixpkgs {
    inherit system;
    overlays = [ (import ./pkgs/overlay.nix) ];
    config.allowUnfree = true;
  };
  upstream = f.inputs.nixpkgs.legacyPackages.${system};
in
import ./lib/drift/detectors/package-absorption.nix {
  lib = pkgs.lib;
  candidates = { inherit (pkgs) dagu dimcode; };
  inherit upstream;
}
'
    let result = (nix-eval-json $expr --expression --cwd $root)
    let landed = ($result | get -o landed | default [])
    $inventory
    | transpose id entry
    | where {|row| $row.entry.kind == "package" }
    | each {|row|
        let entry = $row.entry
        let is_landed = (($landed | where {|item| $item.marker == $entry.marker } | length) > 0)
        {
            id: $"c:($row.id)"
            category: "C"
            subject: $entry.subject
            track: "nixpkgs"
            source: $entry.source
            status: (if $is_landed { "candidate" } else { "pass" })
            coverage: (if $is_landed { "absorbed" } else { "absent" })
            detail: (
                if $is_landed {
                    $"nixpkgs 已有 ($entry.marker)"
                } else {
                    $"nixpkgs 尚无 ($entry.marker)；保留本地"
                }
            )
            evidence: {
                marker: $entry.marker
            }
        }
    }
}
