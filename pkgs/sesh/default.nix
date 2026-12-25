{
  lib,
  stdenvNoCC,
  sesh-x86_64-linux,
  sesh-aarch64-darwin,
}:
let
  sources = {
    x86_64-linux = sesh-x86_64-linux;
    aarch64-darwin = sesh-aarch64-darwin;
  };

  source =
    sources.${stdenvNoCC.hostPlatform.system}
      or (throw "sesh: unsupported system ${stdenvNoCC.hostPlatform.system}");
in
stdenvNoCC.mkDerivation {
  pname = "sesh";
  inherit (source) version src;

  sourceRoot = ".";
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 sesh "$out/bin/sesh"
    install -Dm644 share/man/man1/sesh.1 "$out/share/man/man1/sesh.1"
    runHook postInstall
  '';

  meta = {
    description = "Smart terminal session manager";
    homepage = "https://github.com/joshmedeski/sesh";
    license = lib.licenses.mit;
    mainProgram = "sesh";
    platforms = builtins.attrNames sources;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };

  # NOTE: nixpkgs 已有 `sesh`（flake-locked nixpkgs 为 2.34.0），但那个版本
  # 尚无 Rex multiplexer 支持（`sesh rex` 不存在）。这里有意覆盖为上游
  # v2.39.0 的预编译 release，给 Rex 试用用；等 nixpkgs 的 sesh 升级到支持
  # `sesh rex` 后删掉 `pkgs/sesh/` 与 `pkgs/default.nix` 里的条目即可。
  # 因此不写 `passthru.absentFromNixpkgs`：它不是“nixpkgs 没有的包”，
  # 而是 knowingly 的版本覆盖，避免收编检查把它误判为待删除的本地包。
}
