pkgs:
let
  sources = pkgs.callPackage ./sources.nix { };
in
{
  dagu = pkgs.callPackage ./dagu {
    inherit (sources)
      dagu-x86_64-linux
      dagu-aarch64-darwin
      ;
  };
  apm-bin = pkgs.callPackage ./apm-bin {
    inherit (sources)
      apm-bin-x86_64-linux
      apm-bin-aarch64-linux
      apm-bin-aarch64-darwin
      apm-bin-x86_64-darwin
      ;
  };

  archon = pkgs.callPackage ./archon {
    inherit (sources)
      archon-x86_64-linux
      archon-aarch64-darwin
      archon-forge-github-x86_64-linux
      archon-forge-github-aarch64-darwin
      archon-provider-claude-x86_64-linux
      archon-provider-claude-aarch64-darwin
      ;
  };

  dimcode = pkgs.callPackage ./dimcode { };

  mq = pkgs.callPackage ./mq {
    inherit (sources)
      mq-x86_64-linux
      mq-aarch64-darwin
      ;
  };

  opencli = pkgs.callPackage ./opencli {
    inherit (sources) opencli opencli-lock;
  };

  # sesh: 覆盖 nixpkgs 2.34.0（不支持 Rex multiplexer），见 pkgs/sesh/default.nix NOTE。
  sesh = pkgs.callPackage ./sesh {
    inherit (sources)
      sesh-x86_64-linux
      sesh-aarch64-darwin
      ;
  };
}
