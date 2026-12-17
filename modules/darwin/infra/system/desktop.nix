# macOS 桌面交互偏好：Dock / Finder / 触控板 / 窗口管理 / Spaces。
_: {
  system.defaults = {
    # Dock settings
    dock = {
      # Smaller dock size as requested
      tilesize = 2;
      magnification = false;

      # Adjusted proportionally
      # 16 < size < 128
      largesize = 16;
      orientation = "left";
      autohide = true;
      autohide-delay = 0.0;
      autohide-time-modifier = 0.0;
      show-recents = false;
      persistent-apps = [ ];
      static-only = false;
      launchanim = false;

      # Hot Corner
      # Mac的hot corner其实挺傻的（非常干扰，导致误操作），所以全部取消掉
      # https://mynixos.com/nix-darwin/option/system.defaults.dock.wvous-bl-corner
      wvous-tl-corner = 1; # top-left
      wvous-tr-corner = 1; # top-right
      wvous-bl-corner = 1; # bottom-left
      wvous-br-corner = 1; # bottom-right

      # Mission Ctrl 相关
      #
      # Automatically rearrange Spaces based on most recent use → 关
      mru-spaces = false;
      # Group windows by application → 开
      expose-group-apps = true;
    };

    # Finder settings
    finder = {
      AppleShowAllFiles = true;
      ShowPathbar = true;
      ShowStatusBar = true;
      FXDefaultSearchScope = "SCcf";
      FXPreferredViewStyle = "clmv"; # Column view
      CreateDesktop = false;
      FXEnableExtensionChangeWarning = false;
      _FXShowPosixPathInTitle = true;
      QuitMenuItem = true;
      AppleShowAllExtensions = true;
      # 30 天自动清空废纸篓，防止废纸篓长期占盘（原生声明式）
      FXRemoveOldTrashItems = true;
    };

    # Trackpad settings
    trackpad = {
      ActuationStrength = 0;
      Clicking = true;
      Dragging = false;

      # !!!
      # 启用三指拖拽功能
      # 【三指拖移功能】可以直接拖拽窗口、选中文本、图片，相当于之前单指点按的所有操作的快捷操作。设置之后，需要使用四指进行窗口切换。
      TrackpadThreeFingerDrag = true;

      FirstClickThreshold = 0;
      SecondClickThreshold = 1;
      # 启用右键点击
      TrackpadRightClick = true;
      # 三指轻点触发 Look up
      TrackpadThreeFingerTapGesture = 2;
    };

    # Window manager settings
    WindowManager = {
      # window分组策略
      AppWindowGroupingBehavior = true;

      # 自动隐藏 Stage Manager 条
      AutoHide = false;
      # 开启点击壁纸显示桌面
      EnableStandardClickToShowDesktop = true;

      # 平铺窗口时启用边距
      # Tiled windows have margins (Dock & Desktop -> window) -> Turn off
      EnableTiledWindowMargins = false;

      # 启用拖动窗口到屏幕边缘进行平铺
      EnableTilingByEdgeDrag = true;
      # 启用按住 Alt 键进行窗口平铺
      EnableTilingOptionAccelerator = true;
      # 启用拖动窗口到菜单栏进行全屏填充
      EnableTopTilingByEdgeDrag = true;
      # 禁用Stage Manager
      GloballyEnabled = false;
      HideDesktop = false;
      # 隐藏桌面图标
      StandardHideDesktopIcons = true;
      # 隐藏桌面小部件
      StandardHideWidgets = true;
      # 隐藏 Stage Manager 中的小部件
      StageManagerHideWidgets = true;
    };

    # Mission control settings
    spaces = {
      # Displays have separate Spaces → 关
      # 表示 Spaces 跨显示器（即 UI 里的 “Displays have separate Spaces” 关闭）
      # 注意：nix-darwin 的选项是反的
      spans-displays = true;
    };

    CustomUserPreferences = {
      # nix-darwin 的 system.defaults.dock 没有暴露这个键，只能写原始 user default。
      # Drag windows to top of screen to enter Mission Control → 关
      "com.apple.dock" = {
        enterMissionControlByTopWindowDrag = false;
      };

      # 怎么关闭 mac 的触摸板？
      # 在Accessibility中，勾选“有鼠标或无线触控板时忽略内置触控板”。需要注意的是，只有 magic mouse 才能识别，其他鼠标识别不出来，无法关闭触摸板。
      # https://github.com/nix-darwin/nix-darwin/issues/1572/
      #        "com.apple.AppleMultitouchTrackpad" = {
      #          USBMouseStopsTrackpad = 1;
      #        };
      #        "com.apple.driver.AppleBluetoothMultitouch.trackpad" = {
      #          USBMouseStopsTrackpad = 1;
      #        };
    };
  };
}
