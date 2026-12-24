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
}
