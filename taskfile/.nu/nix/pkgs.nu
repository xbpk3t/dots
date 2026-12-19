use ./eval.nu [nix-eval-json]

# 读取 drift inventory（唯一事实源）；absent 检查与 drift C 类共用。
export def load-inventory [root: path]: nothing -> record {
    nix-eval-json 'import ./lib/drift/inventory.nix' --expression --cwd $root
}

# 用本仓 overlay 的本地包对比未叠加 overlay 的 nixpkgs。
# 固定 x86_64-linux：dagu 只发 linux_amd64；CI 也是 Linux。
# 返回 { landed: list<{ package, marker }>, ok: bool }。
export def package-absorption [root: path, inventory: record]: nothing -> record<landed: list<record>, ok: bool> {
    # candidates 从 inventory 的 package 条目派生，新增本地包只需登记一次。
    let markers = (
        $inventory
        | values
        | where {|entry| $entry.kind == "package" }
        | get marker
        | uniq
    )
    if ($markers | is-empty) {
        return { landed: [], ok: true }
    }
    let expr = '
let
  markers = builtins.fromJSON (builtins.getEnv "SIZE_MARKERS");
  f = builtins.getFlake (toString ./.);
  system = "x86_64-linux";
  pkgs = (import ./lib/special-args.nix {
    inputs = f.inputs;
    globals = import ./lib/meta/facts/globals.nix;
  }).mkPkgsFrom f.inputs.nixpkgs system;
  upstream = f.inputs.nixpkgs.legacyPackages.${system};
  candidates = builtins.listToAttrs (map (name: {
    inherit name;
    value = builtins.getAttr name pkgs;
  }) markers);
in
import ./lib/drift/detectors/package-absorption.nix {
  lib = pkgs.lib;
  inherit candidates upstream;
}
'
    with-env { SIZE_MARKERS: ($markers | to json --raw) } {
        nix-eval-json $expr --expression --cwd $root
    }
}
