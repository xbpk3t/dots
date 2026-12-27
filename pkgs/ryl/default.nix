{
  lib,
  stdenv,
  ryl-x86_64-linux,
  ryl-aarch64-darwin,
}:
let
  sources = {
    x86_64-linux = ryl-x86_64-linux;
    aarch64-darwin = ryl-aarch64-darwin;
  };

  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "ryl: unsupported system ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation {
  pname = "ryl";
  inherit (source) version src;

  # release tarball 根目录是 ryl 二进制和 license 文件，解包后直接装主程序。
  sourceRoot = ".";
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 ryl $out/bin/ryl
    runHook postInstall
  '';

  meta = {
    description = "Fast YAML linter and formatter";
    homepage = "https://github.com/owenlamont/ryl";
    license = with lib.licenses; [
      mit
      asl20
    ];
    mainProgram = "ryl";
    platforms = [
      "x86_64-linux"
      "aarch64-darwin"
    ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };

  passthru.absentFromNixpkgs = "ryl";
}
