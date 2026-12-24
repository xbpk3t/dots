{
  lib,
  stdenv,
  runCommand,
  autoPatchelfHook,
  python3,
  archon-x86_64-linux,
  archon-aarch64-darwin,
  archon-forge-github-x86_64-linux,
  archon-forge-github-aarch64-darwin,
  archon-provider-claude-x86_64-linux,
  archon-provider-claude-aarch64-darwin,
  archon-provider-pi-x86_64-linux,
  archon-provider-pi-aarch64-darwin,
  archon-provider-pi-wasm,
  archon-server-x86_64-linux,
  archon-server-aarch64-darwin,
  archon-web,
}:
let
  sources = {
    x86_64-linux = {
      cli = archon-x86_64-linux;
      forge = archon-forge-github-x86_64-linux;
      provider = archon-provider-claude-x86_64-linux;
      providerPi = archon-provider-pi-x86_64-linux;
      server = archon-server-x86_64-linux;
      serverAsset = "archon-server-linux-x64";
    };
    aarch64-darwin = {
      cli = archon-aarch64-darwin;
      forge = archon-forge-github-aarch64-darwin;
      provider = archon-provider-claude-aarch64-darwin;
      providerPi = archon-provider-pi-aarch64-darwin;
      server = archon-server-aarch64-darwin;
      serverAsset = "archon-server-darwin-arm64";
    };
  };

  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "archon: unsupported system ${stdenv.hostPlatform.system}");

  version = source.cli.version;

  # receipt 的 commit 字段 schema 只要求 40 位 hex（/^[0-9a-f]{40}$/），运行时不与 CLI
  # 的 Git commit（v0.20.2 为 ab9e3062...）比较；从版本派生保证随 nvfetcher 升版自动
  # 变化，仅 `plugin list` / receipt 展示用。升级时留意上游是否开始校验真实 commit。
  commit = builtins.substring 0 40 (builtins.hashString "sha256" "archon-${version}");

  # 上游 0.20.2 的 doctor 按 binary 路径识别安装来源，只认 Homebrew Cellar，其它
  # compiled binary 都显示为 quick-installer。不要运行 `archon update`，升级走 nvfetcher。
  archon = stdenv.mkDerivation {
    pname = "archon";
    inherit version;

    # release 资产是 bun --compile 生成的单个 ELF/Mach-O：每个都内嵌完整 Bun
    # runtime（~105MiB），不解包、不 strip。
    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;
    dontStrip = true;

    nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [ autoPatchelfHook ];
    buildInputs = lib.optionals stdenv.hostPlatform.isLinux [ stdenv.cc.cc.lib ];

    installPhase = ''
      runHook preInstall
      install -Dm755 ${source.cli.src} $out/bin/archon
      install -Dm755 ${source.forge.src} $out/libexec/archon/archon-forge-github
      install -Dm755 ${source.provider.src} $out/libexec/archon/archon-provider-claude
      install -Dm755 ${source.providerPi.src} $out/libexec/archon/archon-provider-pi
      install -Dm644 ${archon-provider-pi-wasm.src} $out/libexec/archon/photon_rs_bg.wasm
      runHook postInstall
    '';

    meta = {
      description = "Factory builder: YAML workflows run by AI agents and scripts (CLI with forge-GitHub, Claude and Pi provider plugins)";
      homepage = "https://github.com/coleam00/Archon";
      license = lib.licenses.mit;
      mainProgram = "archon";
      platforms = [
        "x86_64-linux"
        "aarch64-darwin"
      ];
      sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    };

    # 本地打包只因为 nixpkgs 没有它。nixpkgs 收编后删掉本地包并改用上游。
    passthru.absentFromNixpkgs = "archon";
  };

  # 声明式插件需要 archon 的 receipt 布局：forge 可直接扫描 plugins 目录；
  # maintained provider 必须带 receipt（含 plugin 自己 initialize 返回的 descriptor
  # 与文件 sha256），运行时每条 session 会用 live descriptor 对照 receipt。
  pluginReceipts =
    runCommand "archon-plugin-receipts-${version}"
      {
        nativeBuildInputs = [ python3 ];
      }
      ''
        python3 ${./generate-receipts.py} "$out" \
          "${archon}/libexec/archon/archon-provider-claude" \
          "${archon}/libexec/archon/archon-provider-pi" \
          "${archon}/libexec/archon/photon_rs_bg.wasm" \
          "${archon}/libexec/archon/archon-forge-github" \
          "${version}" \
          "${commit}"
      '';

  # `archon serve` 只从 ARCHON_HOME/server/<version>/archon-server-<target> 和
  # ARCHON_HOME/web-dist/<version>/ 找资产；HM 把这些路径软链到该输出，避免首次运行联网下载。
  # 独立派生，只有 enable serve 的 host 才进入 closure。
  serveAssets =
    assert lib.assertMsg (source.server.version == version && archon-web.version == version)
      "archon-serve-assets: version mismatch (cli ${version}, server ${source.server.version}, web ${archon-web.version})";
    stdenv.mkDerivation {
      pname = "archon-serve-assets";
      inherit version;

      dontUnpack = true;
      dontConfigure = true;
      dontBuild = true;
      dontStrip = true;

      nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [ autoPatchelfHook ];
      buildInputs = lib.optionals stdenv.hostPlatform.isLinux [ stdenv.cc.cc.lib ];

      installPhase = ''
        runHook preInstall
        install -Dm755 ${source.server.src} $out/server/${source.serverAsset}
        mkdir -p $out/web-dist
        tar -xzf ${archon-web.src} -C $out/web-dist --strip-components=1
        test -f $out/web-dist/index.html
        runHook postInstall
      '';

      meta = {
        description = "Archon serve assets (server binary and web UI dist)";
        homepage = "https://github.com/coleam00/Archon";
        license = lib.licenses.mit;
        platforms = [
          "x86_64-linux"
          "aarch64-darwin"
        ];
        sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
      };
    };
in
archon
// {
  inherit pluginReceipts serveAssets;
  passthru = (archon.passthru or { }) // {
    inherit pluginReceipts serveAssets;
  };
}
