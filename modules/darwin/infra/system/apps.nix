{ userMeta, ... }:
let
  inherit (userMeta) username;
in
{
  system.defaults = {
    screencapture = {
      type = "png";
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
        "save-selections" = true;
        "showsCursor" = false;
      };
    };
  };
}
