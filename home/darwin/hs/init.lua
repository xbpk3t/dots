hs.logger.defaultLogLevel = "info"

hs.ipc = require("hs.ipc")

local alerts = dofile(hs.configdir .. "/Spoons/shared_alerts.lua")

local _timers = _G.__hs_timers or {}
_G.__hs_timers = _timers

local function loadSpoon(name, onLoad)
  local ok, err = pcall(function()
    hs.loadSpoon(name)
    if onLoad then
      onLoad()
    end
    spoon[name]:start()
  end)
  if not ok then
    alerts.error(name .. " 加载失败")
    print(name .. " 错误:", err)
  end
end

loadSpoon("AudioControl")

loadSpoon("ChromeTabLimit", function()
  alerts.success("ChromeTabLimit 加载成功")
end)

local successLimitCoord, errLimitCoord = pcall(function()
  local limits = dofile(hs.configdir .. "/Spoons/shared_limit_alerts.lua")
  local function tickLimitSpoons()
    if spoon.ChromeTabLimit then
      local ok, e = pcall(function()
        spoon.ChromeTabLimit:checkNow()
      end)
      if not ok then
        hs.logger.new("init").e("ChromeTabLimit tick 错误: " .. tostring(e))
      end
    end
  end
  _timers.coordinator = hs.timer.doEvery(limits.checkInterval, tickLimitSpoons)
  tickLimitSpoons()
  hs.logger.new("init").i("limit coordinator started interval=" .. tostring(limits.checkInterval) .. "s")
end)
if not successLimitCoord then
  print("limit coordinator 错误:", errLimitCoord)
end

loadSpoon("ChromeRunawayWatch")

loadSpoon("HearingToggle")

loadSpoon("Hotkeys")

_timers.healthReminder = hs.timer.doEvery(40 * 60, function()
  alerts.info("站起来活动一下吧！")
end)

alerts.success("Hammerspoon 配置已重载")
hs.logger.new("init").i("Hammerspoon configuration loaded successfully")
