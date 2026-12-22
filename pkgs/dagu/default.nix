{
  lib,
  stdenv,
  dagu-x86_64-linux,
  dagu-aarch64-darwin,
}:
let
  sources = {
    x86_64-linux = dagu-x86_64-linux;
    aarch64-darwin = dagu-aarch64-darwin;
  };

  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "dagu: unsupported system ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation {
  pname = "dagu";
  inherit (source) version src;

  sourceRoot = ".";

  installPhase = ''
    install -Dm755 dagu $out/bin/dagu
  '';

  meta = {
    description = "DAG-based workflow engine";
    homepage = "https://github.com/dagucloud/dagu";
    license = lib.licenses.gpl3Plus;
    mainProgram = "dagu";
    platforms = [
      "x86_64-linux"
      "aarch64-darwin"
    ];
  };

  # 本地打包只因为 nixpkgs 没有它。nixpkgs 收编后由
  # lib/drift/detectors/package-absorption.nix 在 drift CI 报告里提示改成用上游包。
  passthru.absentFromNixpkgs = "dagu";
}
