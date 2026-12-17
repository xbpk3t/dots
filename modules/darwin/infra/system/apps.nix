# macOS 自带应用 / 工具类偏好：截图、日历、活动监视器。
{ userMeta, ... }:
let
  inherit (userMeta) username;
in
{
  system.defaults = {
    # https://mynixos.com/nix-darwin/options/system.defaults.screencapture
    # 仅作配置。日常还是使用 Xnip 作为主力截图工具，因为
    ## 1、不支持 直接标注（需要截图后，点击右下角出现的缩略图，进入编辑/标注。或者在Finder中Markup标注（这就需要文件必须存到本地之后，才能操作。不能直接放到Clipboard里））
    ## 2、不支持 滚动截图
    # Shift + Command + 3 (全屏)、
    # Shift + Command + 4 (选区域/窗口)
    # Shift + Command + 5 (打开截屏工具栏，可录屏)
    # 如果按住Control 可以直接复制到Clipboard
    screencapture = {
      type = "png";
      # 或 "clipboard" / "preview" ...
      target = "file";
      location = "/Users/${username}/Downloads";
      disable-shadow = true;
      include-date = false;
      show-thumbnail = false;
    };

    iCal = {
      "first day of week" = "Monday";
      "TimeZone support enabled" = true;
      CalendarSidebarShown = true;
    };

    ActivityMonitor = {
      # Dock 图标显示网络使用情况
      IconType = 2;
      # 打开时显示主窗口
      OpenMainWindow = true;
      # 100显示所有进程；101：显示所有进程（按层级结构）；102：仅显示当前用户的进程；
      ShowCategory = 101;
      # 按 CPU 使用率排序（需确认具体列名）
      SortColumn = "CPUUsage";
      # 降序排序
      SortDirection = 0;
    };

    CustomUserPreferences = {
      # system.defaults.screencapture 只覆盖了常用项。在 CustomUserPreferences 里配置 CMD+Shift+5 的具体配置项
      "com.apple.screencapture" = {
        # 记住上次选区
        "save-selections" = true;
        # 例：是否包含鼠标指针（按需）
        "showsCursor" = false;
      };
    };
  };
}
