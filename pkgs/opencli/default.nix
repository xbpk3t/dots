{
  lib,
  buildNpmPackage,
  opencli,
  opencli-lock,
}:
buildNpmPackage {
  pname = "opencli";
  inherit (opencli) version;

  inherit (opencli) src;

  # npm tarball 不带 package-lock.json；buildNpmPackage 校验 npmDeps 需要它。
  postPatch = ''
    cp ${opencli-lock.src} package-lock.json
  '';

  npmDepsHash = "sha256-bUZiCGtNu4j3CNKsxPrlv+EeU7t6k3sZd0YOTAv5fQo=";

  # npm 包已带编译好的 dist/，不需要再跑 TypeScript 构建。
  dontNpmBuild = true;

  # 只装 runtime 依赖；postinstall 写 shell completion / 拉 adapter 的逻辑由
  # npmConfigHook 的 --ignore-scripts 跳过。
  npmInstallFlags = [ "--omit=dev" ];

  meta = {
    description = "Make any website your CLI & run Browser Use on your logged-in Chrome";
    homepage = "https://github.com/jackwener/OpenCLI";
    license = lib.licenses.asl20;
    mainProgram = "opencli";
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
  };

  # 本地打包只因为 nixpkgs 没有它。nixpkgs 收编后由
  # lib/drift/detectors/package-absorption.nix 在 drift CI 报告里提示。
  passthru.absentFromNixpkgs = "opencli";
}
