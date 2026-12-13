use ../base/mod.nu *
use ../nix/eval.nu [nix-eval-json]

# C 类：用本仓 overlay 的 dagu/dimcode 对比未叠加 overlay 的 nixpkgs。
# 固定 x86_64-linux：dagu 只发 linux_amd64；CI 也是 Linux。
export def package-findings [root: path]: nothing -> list<record> {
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
    if $result.ok {
        return []
    }
    $result.landed
    | each {|item|
        {
            id: $"c:($item.package)"
            category: "C"
            subject: $item.package
            track: "nixpkgs"
            source: $"pkgs/($item.package)"
            status: "candidate"
            coverage: "absorbed"
            evidence: {
                marker: $item.marker
            }
        }
    }
}
