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

  # archon: upstream Bun compiled release binaries（CLI + forge-github + provider-claude/pi）。
  # 每个二进制各带一份 Bun runtime（~105MiB）；nixpkgs 未收录，本地合成一个包。
  # serve 资产（server + web dist）是独立输出 archon.serveAssets，不装 serve 的 host 不拉。
  archon = pkgs.callPackage ./archon {
    inherit (sources)
      archon-x86_64-linux
      archon-aarch64-darwin
      archon-forge-github-x86_64-linux
      archon-forge-github-aarch64-darwin
      archon-provider-claude-x86_64-linux
      archon-provider-claude-aarch64-darwin
      archon-provider-pi-x86_64-linux
      archon-provider-pi-aarch64-darwin
      archon-provider-pi-wasm
      archon-server-x86_64-linux
      archon-server-aarch64-darwin
      archon-web
      ;
  };

  dimcode = pkgs.callPackage ./dimcode { };

  hadolint = pkgs.callPackage ./hadolint {
    inherit (sources)
      hadolint-x86_64-linux
      hadolint-aarch64-linux
      hadolint-aarch64-darwin
      ;
  };

  mq = pkgs.callPackage ./mq {
    inherit (sources)
      mq-x86_64-linux
      mq-aarch64-darwin
      ;
  };

  opencli = pkgs.callPackage ./opencli {
    inherit (sources) opencli opencli-lock;
  };

  ryl = pkgs.callPackage ./ryl {
    inherit (sources)
      ryl-x86_64-linux
      ryl-aarch64-darwin
      ;
  };

  # sesh: 覆盖 nixpkgs 2.34.0（不支持 Rex multiplexer），见 pkgs/sesh/default.nix NOTE。
  sesh = pkgs.callPackage ./sesh {
    inherit (sources)
      sesh-x86_64-linux
      sesh-aarch64-darwin
      ;
  };
}
