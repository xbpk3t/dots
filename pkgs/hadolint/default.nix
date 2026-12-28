{
  lib,
  stdenv,
  hadolint-x86_64-linux,
  hadolint-aarch64-linux,
  hadolint-aarch64-darwin,
}:
let
  sources = {
    x86_64-linux = hadolint-x86_64-linux;
    aarch64-linux = hadolint-aarch64-linux;
    aarch64-darwin = hadolint-aarch64-darwin;
  };

  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "hadolint: unsupported system ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation {
  pname = "hadolint";
  inherit (source) version src;

  # release 是单个静态二进制；不解包、不改文件。
  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 $src $out/bin/hadolint
    runHook postInstall
  '';

  meta = {
    description = "Dockerfile linter, validate inline bash, written in Haskell";
    homepage = "https://github.com/hadolint/hadolint";
    license = lib.licenses.gpl3Only;
    mainProgram = "hadolint";
    platforms = builtins.attrNames sources;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };

  # NOTE: nixpkgs 已有 `hadolint`，但其 Haskell 构建 closure 带 GHC（~5.5 GiB），
  # 被 size gate deny。这里覆盖为上游预编译静态二进制；等 nixpkgs 换成预编译
  # 或 closure 足够小后删掉 `pkgs/hadolint/` 与 `pkgs/default.nix` 里的条目即可。
  # 因此不写 `passthru.absentFromNixpkgs`：它不是“nixpkgs 没有的包”，
  # 而是 knowingly 的替换，避免收编检查把它误判为待删除的本地包。
}
