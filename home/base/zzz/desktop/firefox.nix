{
  pkgs,
  config,
  lib,
  ...
}:
let
  cfg = config.modules.desktop.firefox;
in
{
  options.modules.desktop.firefox = with lib; {
    enable = mkEnableOption "Firefox Enable";
  };

  config = lib.mkIf cfg.enable {
    home.sessionVariables = {
      "MOZ_USE_XINPUT2" = "1";
      "MOZ_ENABLE_WAYLAND" = "1";

      "MOZ_WEBRENDER" = "1";
    };

    # 在mac上可以使用hm安装的ff，但是样式完全错误（比如说 UI缩放），但是使用brew安装的ff就是可用的。我对比了前后两个方案生成的相应ff配置文件，也没什么头绪。所以最终选择直接禁止在mac上使用hm安装的ff
    # !!! 注意firefox不支持类似 ghostty.nix 的 package这么处理，所以只能在mac上直接禁用该hm配置
    programs.firefox = {
      enable = pkgs.stdenv.hostPlatform.isLinux;
      package = pkgs.firefox;

      languagePacks = [
        "zh-CN"
        "en-US"
      ];

      profiles = {
        default = {
          id = 0;
          name = "default";
          isDefault = true;

          search = {
            force = true;
            default = "google";

            order = [
              "google"
              "ddg"
            ];

            engines = {
              "bing".metaData.hidden = true;
              "amazondotcom-us".metaData.hidden = true;
            };
          };

          settings = {
            "widget.wayland.high-dpi-rendering" = true;

            "layers.acceleration.force-enabled" = true;

            "media.ffmpeg.vaapi.enabled" = true;
            "media.gpu-process-kill-and-launch" = true;
            "media.ffmpeg.hwaccel.enabled" = true;

            "privacy.trackingprotection.enabled" = true;
            "privacy.trackingprotection.socialtracking.enabled" = true;
            "privacy.donottrackheader.enabled" = true;

            "privacy.clearOnShutdown.cookies" = false;
            "privacy.clearOnShutdown.history" = false;
            "network.cookie.cookieBehavior" = 1;

            "network.http.max-connections" = 48;
            "network.http.max-persistent-connections-per-server" = 12;

            "network.http.http3.enabled" = true;

            "network.proxy.type" = 4;

            "browser.startup.preXulSkeletonUI" = false;
            "browser.cache.disk.capacity" = 1048576;
            "browser.cache.memory.enable" = true;
            "browser.cache.memory.capacity" = -1;
            "browser.cache.memory.max_entry_size" = 52428;

            "image.mem.decode_bytes_at_a_time" = 32768;

            "browser.toolbars.bookmarks.visibility" = "never";
            "browser.tabs.warnOnClose" = false;
            "browser.tabs.tabMinWidth" = 50;
            "browser.contentblocking.category" = "strict";

            "browser.tabs.unloadOnLowMemory" = true;
            "browser.tabs.min-inactive-duration-before-unload" = 30000;

            "dom.ipc.processCount" = 4;
            "dom.ipc.processCount.webLargeMemory" = 4;

            "datareporting.healthreport.uploadEnabled" = false;
            "toolkit.telemetry.enabled" = false;
            "toolkit.telemetry.archive.enabled" = false;

            "pdfjs.disabled" = false;
            "pdfjs.enabledCache.state" = true;

            "gfx.webrender.all" = true;
            "gfx.webrender.compositor" = true;

            "identity.fxaccounts.enabled" = false;

            "font.minimum-size.x-western" = 14;
            "font.default.zh-CN" = "sans-serif";
            "font.minimum-size.zh-CN" = 14;
            "font.name.sans-serif.zh-CN" = "PingFang SC";
            "font.name.serif.zh-CN" = "PingFang SC";

            "font.size.monospace.zh-CN" = 14;
            "font.size.variable.zh-CN" = 14;

            "sidebar.verticalTabs" = true;
            "sidebar.verticalTabs.dragToPinPromo.dismissed" = true;
          };
        };
      };

      policies = {
        DisableTelemetry = true;
        DisableFirefoxStudies = true;
        DisablePocket = true;

        DontCheckDefaultBrowser = true;
        DisplayBookmarksToolbar = "never";
        DisplayMenuBar = "default-off";

        DisableFirefoxAccounts = true;

        EnableTrackingProtection = {
          Value = true;
          Locked = false;
          Cryptomining = true;
          Fingerprinting = true;
          EmailTracking = true;
        };
        EncryptedMediaExtensions = {
          Enabled = true;
          Locked = false;
        };
        FirefoxHome = {
          Search = true;
          TopSites = false;
          SponsoredTopSites = false;
          Highlights = false;
          Pocket = false;
          SponsoredPocket = false;
          Snippets = false;
          Locked = false;
        };

        PasswordManagerEnabled = false;
        OfferToSaveLogins = false;

        DisableFormHistory = true;
        AutofillAddressEnabled = false;
        AutofillCreditCardEnabled = false;

        NoDefaultBookmarks = false;

        TranslateEnabled = false;

        SanitizeOnShutdown = {
          Cache = false;
          Cookies = false;
          Downloads = false;
          FormData = false;
          History = false;
          Sessions = false;
          SiteSettings = false;
          OfflineApps = false;
          LockPreferences = false;
        };

        Preferences = {
          "browser.tabs.hoverPreview.enabled" = {
            Value = false;
            Status = "locked";
          };
          "browser.tabs.hoverPreview.showThumbnails" = {
            Value = false;
            Status = "locked";
          };
          "browser.ctrlTab.sortByRecentlyUsed" = {
            Value = true;
            Status = "locked";
          };

          "browser.fullscreen.autohide" = {
            Value = false;
            Status = "locked";
          };

          "layout.css.devPixelsPerPx" = {
            Value = "1.1";
            Status = "locked";
          };
          "browser.zoom.full" = {
            Value = false;
            Status = "locked";
          };

          "browser.ctrlTab.recentlyUsedOrder" = {
            Value = true;
            Status = "locked";
          };
          "browser.ctrlTab.previews" = {
            Value = false;
            Status = "locked";
          };
        };
      };
    };
  };
}
