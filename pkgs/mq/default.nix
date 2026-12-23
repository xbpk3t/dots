{
  lib,
  stdenv,
  mq-x86_64-linux,
  mq-aarch64-darwin,
}:
let
  sources = {
    x86_64-linux = mq-x86_64-linux;
    aarch64-darwin = mq-aarch64-darwin;
  };

  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "mq: unsupported system ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation {
  pname = "mq";
  inherit (source) version src;

  # release 是单个静态二进制：Linux 用 musl，Darwin 用 arm64；不解包、不改文件。
  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 $src $out/bin/mq
    runHook postInstall
  '';

  meta = {
    description = "Jq-like command-line tool for markdown processing";
    homepage = "https://github.com/harehare/mq";
    license = lib.licenses.mit;
    mainProgram = "mq";
    platforms = [
      "x86_64-linux"
      "aarch64-darwin"
    ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };

  # 本地打包只因为 nixpkgs 没有它。nixpkgs 收编后把来源切回上游并删掉本地包。
  passthru.absentFromNixpkgs = "mq";
}
