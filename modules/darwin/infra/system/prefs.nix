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
  # 通用 macOS 系统/全局域基线（非 Tahoe 专属）。
  # 本目录按 topic 拆分：
  #   prefs.nix      系统核心 / NSGlobalDomain / Control Center
  #   desktop.nix    Dock / Finder / 触控板 / WindowManager / Spaces
  #   apps.nix       screencapture / iCal / ActivityMonitor
  #   privacy.nix    Siri / Apple Intelligence / 隐私 profile / 第三方后台项
  #   debloat.nix    后台 launchd 服务禁用（保持 SIP 开）
  #   login-items.nix legacy launchd login items 白名单
  #   de-tahoe.nix   Tahoe / Liquid Glass 专属（可整文件 cutoff）
  # 上级目录 ads.nix：个性化广告 / 诊断上报
  system = {
    # Set the primary user for this specific machine (can be overridden)
    primaryUser = username;

    defaults = {
      # Global settings
      NSGlobalDomain = {
        # Time configuration
        AppleICUForce24HourTime = true;

        # 设置全局 Dark Mode
        # Dark or null for light mode
        AppleInterfaceStyle = "Dark";

        # Keyboard settings
        KeyRepeat = 2; # Set to fastest
        InitialKeyRepeat = 15;
        AppleKeyboardUIMode = 3;

        # Finder settings (removed duplicate AppleShowAllExtensions - already set in finder section)
        NSNavPanelExpandedStateForSaveMode = true;
        NSNavPanelExpandedStateForSaveMode2 = true;
        PMPrintingExpandedStateForPrint = true;
        PMPrintingExpandedStateForPrint2 = true;

        # Trackpad settings
        "com.apple.trackpad.scaling" = 1.5;
        "com.apple.mouse.tapBehavior" = 1;
        "com.apple.trackpad.enableSecondaryClick" = true;

        # Interface settings
        ApplePressAndHoldEnabled = false;
        AppleScrollerPagingBehavior = false;
        # 用来保证IDEA里多个项目设置为在同一窗口内以 Tab 形式打开
        AppleWindowTabbingMode = "always";
        NSAutomaticWindowAnimationsEnabled = false;
        NSUseAnimatedFocusRing = false;
        # 关闭窗口背景跟壁纸取色（key 语义：true = 不染色）
        AppleReduceDesktopTinting = true;

        # Automatic spelling correction
        NSAutomaticSpellingCorrectionEnabled = false;
        NSAutomaticCapitalizationEnabled = false;
        NSAutomaticDashSubstitutionEnabled = false;
        NSAutomaticPeriodSubstitutionEnabled = false;
        NSAutomaticQuoteSubstitutionEnabled = false;

        # When switching to an application, switch to a Space with open windows... → 关
        AppleSpacesSwitchOnActivate = false;
      };

      CustomUserPreferences = {
        # Date format (Language -> Date and number formats)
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

      # Screensaver settings
      screensaver = {
        # 进入屏保后，需要输入密码，才能恢复
        askForPassword = true;
        # 0 秒，立刻要密码
        askForPasswordDelay = 0;
      };

      # Login window settings
      loginwindow = {
        # autoLoginUser 会在启用 FileVault 或公司策略时被系统拒绝，并降低安全性。但是个人使用可以开启该配置项。
        autoLoginUser = username;
        GuestEnabled = false;
        DisableConsoleAccess = false;
        SHOWFULLNAME = true;
        LoginwindowText = "";
      };

      SoftwareUpdate = {
        # 是否自动更新MacOS
        AutomaticallyInstallMacOSUpdates = false;
      };

      # Control Center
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

      # https://mynixos.com/nix-darwin/options/system.defaults.menuExtraClock
      menuExtraClock = {
        ShowSeconds = false;
        Show24Hour = true;
        ShowAMPM = false;
        ShowDayOfWeek = false;
      };
    };

    # 内置 Hearing功能
    # Hearing 目前在ControlCenter里不支持，所以需要通过 activationScript 来实现
    # [2026-05-18] 做了hs的 HearingToggle.spoon，不再需要在MenuBar添加该button
    #  activationScripts.controlCenterHearing.text = ''
    #    # 先确认一下：切 UI 之后一般可以在这里看到对应 key
    #    # /usr/bin/defaults -currentHost read com.apple.controlcenter | /usr/bin/grep -i hearing || true
    #
    #    # 常见：18=显示在菜单栏，24=隐藏（和 Sound / AirDrop 一致）
    #    /usr/bin/defaults -currentHost write com.apple.controlcenter Hearing -int 18
    #  '';
  };

  # Time zone and locale settings
  time = {
    inherit timeZone;
  };

  system.stateVersion = 6;
}
