{
  device = {
    name = "redmi-n13p";
    abi = "arm64-v8a";
    user = 0;
  };

  apps = {
    fdroid.packages = [
      "org.fdroid.fdroid"
      "com.tailscale.ipn"
      "org.kde.kdeconnect_tp"

    ];

    play = [
      "com.tencent.mm"
      "dev.herdr.app"
      "mark.via.gp"
      "com.flomo.app"
      "com.tencent.weread"
      "com.tencent.wetype"
      "com.autonavi.minimap"

      "com.deepseek.chat"
      "com.openai.chatgpt"

      "com.eg.android.AlipayGphone"
      "com.taobao.taobao"
      "com.taobao.idlefish"
      "com.sankuai.meituan"

    ];

    attended = [
      "com.hpbr.bosszhipin"
    ];

    updaters.fdroid = "org.fdroid.fdroid";
    updaters.reown = true;

    cleanup = "report";
  };

  # settings 当前值来自 adb 手工读取（import 在 HyperOS 上失败）。
  android = {
    darkMode = true;

    # Private DNS：opportunistic = 网络支持时自动 DoT，不支持则回落明文；
    # 如需固定 DoT，改成 "dns.alidns.com" 之类的主机名。
    privateDns = "opportunistic";

    defaultApps = {
      browser = "mark.via";
      sms = "com.android.mms";
      dialer = "com.android.contacts";
      home = "com.miui.home";
    };

    settings = {
      secure.lock_screen_show_notifications = 1;
      # 屏幕常亮：dumpsys power mScreenOffTimeoutSetting=2147483647
      system.screen_off_timeout = 2147483647;
    };

    dataSaver.enabled = false;

    # 免打扰：settings global zen_mode=1 → priority
    doNotDisturb.mode = "priority";

    inputMethod = {
      enabled = [ "com.tencent.wetype/.plugin.hld.WxHldService" ];
      default = "com.tencent.wetype/.plugin.hld.WxHldService";
    };

    batteryOptimization.exempt = [
      "com.tailscale.ipn"
    ];

    # 通知权限（Android 13+ 前台服务需要）
    # HyperOS 前置：开发者选项 → "USB 调试（安全设置）"；否则 shell 没有
    # GRANT_RUNTIME_PERMISSIONS，pm grant 会 SecurityException。

  };
}
