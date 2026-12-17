# 用 nix-darwin 固定一组后台 launchd 服务关闭（SIP 保持开启）。
#
# 来源：OleksandrKrupko/mac-os-debloat 的 telemetry preset + Siri/AI + Apple 内容服务
# 中可在 SIP on 下保持关闭的 label（不含 [sip-off] 项），并剔除 speech/Notes/Apple TV/
# 媒体 Continuity 等不明确的项。详见 README 中 `debloat --status` 与 `--list`。
#
# SIP on 时 launchd 会在每次启动丢弃 disable override，因此同时用 nix-darwin 声明一个
# root LaunchDaemon（RunAtLoad + 每 5 分钟）重放 disable；activation 时也会立刻执行一次。
#
# 要撤销：删除本文件/本列表后重新 switch，并手动 `launchctl enable system/<label>` /
# `launchctl enable gui/$(id -u)/<label>`（或重装系统/用工具 --enable-all）。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  labels = [
    "com.apple.AMPArtworkAgent"
    "com.apple.AMPDevicesAgent"
    "com.apple.AMPLibraryAgent"
    "com.apple.AMPSystemPlayerAgent"
    "com.apple.DiagnosticsReporter"
    "com.apple.GenerativeFunctions.agentstored"
    "com.apple.InstallerDiagnostics.installerdiagd"
    "com.apple.InstallerDiagnostics.installerdiagwatcher"
    "com.apple.ReportCrash"
    "com.apple.Siri.agent"
    "com.apple.SiriTTSTrainingAgent"
    "com.apple.amp.mediasharingd"
    "com.apple.appleseed.fbahelperd"
    "com.apple.appleseed.seedusaged"
    "com.apple.appleseed.seedusaged.postinstall"
    "com.apple.assistant_service"
    "com.apple.betaenrollmentagent"
    "com.apple.betaenrollmentd"
    "com.apple.bookassetd"
    "com.apple.bookdatastored"
    "com.apple.callintelligenced"
    "com.apple.diagnosticd"
    "com.apple.diagnosticextensions.osx.spotlight.helper"
    "com.apple.diagnosticservicesd"
    "com.apple.diagnosticspushd"
    "com.apple.ecosystemanalyticsd"
    "com.apple.enhancedloggingd"
    "com.apple.gamed"
    "com.apple.intelligencecontextd"
    "com.apple.intelligencetasksd"
    "com.apple.knowledgeconstructiond"
    "com.apple.libsqlite3.dbtelemetryd"
    "com.apple.loginwindow.LWWeeklyMessageTracer"
    "com.apple.mediastream.mstreamd"
    "com.apple.metadata.mds.spindump"
    "com.apple.metrickitd"
    "com.apple.mlruntimed"
    "com.apple.musicd"
    "com.apple.naturallanguaged"
    "com.apple.newsd"
    "com.apple.proactived"
    "com.apple.proactiveeventtrackerd"
    "com.apple.reversetemplated"
    "com.apple.securityuploadd"
    "com.apple.sharereportingd"
    "com.apple.shazameventsd"
    "com.apple.signpost.signpost_reporter"
    "com.apple.siriappintentsd"
    "com.apple.spindump_agent"
    "com.apple.sportsd"
    "com.apple.spotlightknowledged"
    "com.apple.spotlightknowledged.importer"
    "com.apple.symptomsd.distributed-agent"
    "com.apple.systemstats.daily"
    "com.apple.systemstats.microstackshot_periodic"
    "com.apple.textcontextd"
    "com.apple.textunderstandingd"
    "com.apple.usbctelemetryd"
    "com.apple.visualintelligenced"
  ];

  debloat = pkgs.writeShellApplication {
    name = "dots-debloat";
    text = ''
            uid="$(/usr/bin/id -u -- ${lib.escapeShellArg config.system.primaryUser})"
            labels=(
      ${lib.concatMapStringsSep "\n" (l: "        ${l}") labels}
            )
            for label in "''${labels[@]}"; do
              /bin/launchctl disable "system/$label" >/dev/null 2>&1 || true
              /bin/launchctl disable "gui/$uid/$label" >/dev/null 2>&1 || true
              /bin/launchctl bootout "system/$label" >/dev/null 2>&1 || true
              /bin/launchctl bootout "gui/$uid/$label" >/dev/null 2>&1 || true
            done
    '';
  };
in
{
  # activation 立刻生效一次；nix-darwin 26.11 必须挂 extraActivation。
  system.activationScripts.extraActivation.text = lib.mkAfter ''
    ${debloat}/bin/dots-debloat || true
  '';

  launchd.daemons.dots-debloat = {
    command = "${debloat}/bin/dots-debloat";
    serviceConfig = {
      Label = "local.dots.debloat";
      RunAtLoad = true;
      StartInterval = 300;
      Nice = 10;
      ProcessType = "Background";
      StandardOutPath = "/var/log/dots-debloat.log";
      StandardErrorPath = "/var/log/dots-debloat.log";
    };
  };
}
