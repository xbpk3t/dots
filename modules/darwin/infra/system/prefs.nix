{
  userMeta,
  timeMeta,
  ...
}:
let
  inherit (userMeta) username;
  inherit (timeMeta) timeZone;
in
{
  system = {
    primaryUser = username;

    defaults = {
      NSGlobalDomain = {
        AppleICUForce24HourTime = true;

        # Dark or null for light mode
        AppleInterfaceStyle = "Dark";

        KeyRepeat = 2; # Set to fastest
        InitialKeyRepeat = 15;
        AppleKeyboardUIMode = 3;

        NSNavPanelExpandedStateForSaveMode = true;
        NSNavPanelExpandedStateForSaveMode2 = true;
        PMPrintingExpandedStateForPrint = true;
        PMPrintingExpandedStateForPrint2 = true;

        "com.apple.trackpad.scaling" = 1.5;
        "com.apple.mouse.tapBehavior" = 1;
        "com.apple.trackpad.enableSecondaryClick" = true;

        ApplePressAndHoldEnabled = false;
        AppleScrollerPagingBehavior = false;
        # 用来保证IDEA里多个项目设置为在同一窗口内以 Tab 形式打开
        AppleWindowTabbingMode = "always";
        NSAutomaticWindowAnimationsEnabled = false;
        NSUseAnimatedFocusRing = false;
        # 关闭窗口背景跟壁纸取色（key 语义：true = 不染色）
        AppleReduceDesktopTinting = true;

        NSAutomaticSpellingCorrectionEnabled = false;
        NSAutomaticCapitalizationEnabled = false;
        NSAutomaticDashSubstitutionEnabled = false;
        NSAutomaticPeriodSubstitutionEnabled = false;
        NSAutomaticQuoteSubstitutionEnabled = false;

        # When switching to an application, switch to a Space with open windows... → 关
        AppleSpacesSwitchOnActivate = false;
      };

      CustomUserPreferences = {
        # 默认 Date format 是 Year/Month-Day，这里修改为 Year-Month-Day
        # nix-darwin does not expose this under NSGlobalDomain, so write it as a raw user default.
        "NSGlobalDomain" = {
          AppleICUDateFormatStrings = {
            "1" = "y-MM-dd";
          };
          # 隐藏菜单栏背景（旧偏好，减少菜单栏背景绘制）
          SLSMenuBarUseBlurredAppearance = false;
        };
      };

      CustomSystemPreferences = {
        ".GlobalPreferences" = {
          # 注销（0s表示自动注销）
          "com.apple.autologout.AutoLogOutDelay" = 0;
        };
      };

      screensaver = {
        # 进入屏保后，需要输入密码，才能恢复
        askForPassword = true;
        # 0 秒，立刻要密码
        askForPasswordDelay = 0;
      };

      loginwindow = {
        # autoLoginUser 会在启用 FileVault 或公司策略时被系统拒绝，并降低安全性。但是个人使用可以开启该配置项。
        autoLoginUser = username;
        GuestEnabled = false;
        DisableConsoleAccess = false;
        SHOWFULLNAME = true;
        LoginwindowText = "";
      };

      SoftwareUpdate = {
        AutomaticallyInstallMacOSUpdates = false;
      };

      controlcenter = {
        # Menubar上不展示以下服务
        AirDrop = false;
        NowPlaying = false;
        Display = false;
        Sound = false;
        # 电池百分比：nix-darwin 选项 system.defaults.controlcenter.BatteryShowPercentage
        # （写入 ByHost/com.apple.controlcenter；原值 false，本机实际值 1）
        BatteryShowPercentage = true;
        FocusModes = false;

        Bluetooth = true;
      };

      menuExtraClock = {
        ShowSeconds = false;
        Show24Hour = true;
        ShowAMPM = false;
        ShowDayOfWeek = false;
      };
    };
  };

  time = {
    inherit timeZone;
  };

  system.stateVersion = 6;
}
