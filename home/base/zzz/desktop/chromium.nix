{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.desktop.chromium;
in
{
  options.modules.desktop.chromium = with lib; {
    enable = mkEnableOption "Chromium Enable";
  };

  config = lib.mkIf cfg.enable {
    programs.chromium = {
      enable = true;

      package = pkgs.chromium.override { enableWideVine = true; };

      # ⚠ 同名 switch 只保留最后一个值：`--enable-features` 写两条时后者会
      # 整体覆盖前者（不是追加）。所以所有 feature 必须合并进同一条。
      commandLineArgs = [
        "--ozone-platform-hint=auto"
        "--ozone-platform=wayland"
        "--gtk-version=4"
        "--enable-wayland-ime"

        "--enable-font-antialiasing=1"
        "--disable-skia-runtime-opts"
        "--disable-gpu-process-crash-limit"
        "--disable-lcd-text"
        "--enable-native-gpu-memory-buffers"

        "--no-pings"
        "--disable-domain-reliability"
        "--no-crash-upload"
        "--no-service-autorun"
        "--component-updater=require_encryption"
        "--password-store=gnome-libsecret"

        "--enable-features=FontPrefs,WebUIDarkMode,UseOzonePlatform,PartitionVisitedLinkDatabase,StrictOriginIsolation,ReduceAcceptLanguage,LocalNetworkAccessChecksWebRTC,OpaqueResponseBlockingErrorsForAllFetches"

        "--disable-features=BrowsingTopics,AttributionReporting,Fledge,OptimizationHints,OptimizationHintsFetching,AutofillServerCommunication,EnableHyperlinkAuditing,MediaRouter,EnableSnippets,PreloadMediaEngagementData,MediaEngagementBypassAutoplayPolicies,WebRtcAllowInputVolumeAdjustment,AutofillPaymentCardBenefits,AutofillPaymentCvcStorage,TpcdHeuristicsGrants"

      ];

      extensions = [
        { id = "bgnkhhnnamicmpeenaelnjfhikgbkllg"; }

        { id = "cljbfnedccphacfneigoegkiieckjndh"; }

        { id = "bpoadfkcbjbfhfodiogcnhhhpibjhbnh"; }

        { id = "chphlpgkkbolifaimnlloiipkdnihall"; }

        { id = "ocllfmhjhfmogablefmibmjcodggknml"; }

        { id = "gppongmhjkpfnbhagpmjfkannfbllamg"; }

        { id = "bhghoamapcdpbohphigoooaddinpkbai"; }
      ];
    };
  };
}
