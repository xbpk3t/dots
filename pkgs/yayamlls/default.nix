{
  lib,
  stdenv,
  yayamlls-x86_64-linux,
  yayamlls-aarch64-darwin,
}:
let
  sources = {
    x86_64-linux = yayamlls-x86_64-linux;
    aarch64-darwin = yayamlls-aarch64-darwin;
  };

  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "yayamlls: unsupported system ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation {
  pname = "yayamlls";
  inherit (source) version src;

  # release tarball 根目录是 yayamlls 二进制与文档，解包后直接装主程序。
  sourceRoot = ".";
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 yayamlls $out/bin/yayamlls
    runHook postInstall
  '';

  meta = {
    description = "YAML language server in Go with schema-driven diagnostics, completion and hover";
    homepage = "https://github.com/home-operations/yayamlls";
    license = lib.licenses.agpl3Only;
    mainProgram = "yayamlls";
    platforms = builtins.attrNames sources;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };

  passthru.absentFromNixpkgs = "yayamlls";
}
