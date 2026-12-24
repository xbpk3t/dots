local obj = {}
obj.__index = obj

obj.name = "AudioControl"
obj.version = "2.1.0"
obj.author = "Your Name <your.email@example.com>"
obj.homepage = "https://github.com/your-repo/AudioControl.spoon"
obj.license = "MIT - https://opensource.org/licenses/MIT"

obj.logger = hs.logger.new("AudioControl")

local alerts = dofile(hs.configdir .. "/Spoons/shared_alerts.lua")

--- AudioControl.trustedSSIDs
--- Variable
--- 受信任的 WiFi SSID 白名单（精确匹配，区分大小写）
--- 连接到这些 SSID 时保持 trustedVolume，其他网络使用 untrustedVolume
obj.trustedSSIDs = {
  "212",
}

--- AudioControl.trustedVolume
--- Variable
--- 受信任网络的音量 (0-100)
obj.trustedVolume = 25

--- AudioControl.untrustedVolume
--- Variable
--- 不受信任网络音量（通常设为 0，实现静音策略）
obj.untrustedVolume = 0

--- AudioControl.enableHeadphoneDetection
--- Variable
--- 是否启用 headphone detection（连接耳机后暂停 WiFi 音量管控）
obj.enableHeadphoneDetection = true

--- AudioControl.muteWhenSSIDUnknown
--- Variable
--- 当 SSID 不可读取时是否按不受信任网络处理
--- false: 保持当前音量（推荐，避免误静音）
--- true: 强制应用 untrustedVolume
obj.muteWhenSSIDUnknown = false

--- AudioControl.alertOnSSIDUnavailable
--- Variable
--- 当 SSID 不可读取时，是否显示告警 alert
obj.alertOnSSIDUnavailable = true

--- AudioControl.ssidUnavailableNotifyCooldownSeconds
--- Variable
--- SSID 不可读取告警的冷却时间（秒），避免重复 alert
obj.ssidUnavailableNotifyCooldownSeconds = 600

obj.lastSSID = nil
obj.lastHeadphoneState = nil
obj.wifiWatcher = nil
obj.caffeinateWatcher = nil
obj.wifiInterface = nil
obj.lastSSIDUnavailableNotifyAt = nil
obj.isSSIDCurrentlyUnavailable = false

local notifs = dofile(hs.configdir .. "/Spoons/AudioControl.spoon/notifs.lua")
local wifi = dofile(hs.configdir .. "/Spoons/shared_wifi.lua")

local function shouldNotifySSIDUnavailable(details, force)
  if force then
    return true
  end
  if not obj.alertOnSSIDUnavailable then
    return false
  end
  local now = os.time()
  if
    obj.lastSSIDUnavailableNotifyAt
    and (now - obj.lastSSIDUnavailableNotifyAt) < obj.ssidUnavailableNotifyCooldownSeconds
  then
    return false
  end
  return details and details.active and details.power
end

local function notifySSIDUnavailable(details, force)
  if not shouldNotifySSIDUnavailable(details, force) then
    return
  end
  obj.lastSSIDUnavailableNotifyAt = os.time()
  alerts.error(
    "AudioControl: Unable to read WiFi SSID.\nEnable Location Services for Hammerspoon in:\n"
      .. wifi.locationServicesHint(),
    4
  )
  obj.logger.w("SSID unavailable alert sent; check Hammerspoon Location Services permission")
end

local function isSSIDTrusted(ssid)
  ssid = wifi.normalizeSSID(ssid)
  if not ssid then
    return false
  end

  for _, trustedSSID in ipairs(obj.trustedSSIDs) do
    if ssid == wifi.normalizeSSID(trustedSSID) then
      return true
    end
  end
  return false
end

local function isHeadphoneConnected()
  local currentDevice = hs.audiodevice.defaultOutputDevice()
  if not currentDevice then
    return false
  end

  local deviceName = currentDevice:name()
  local headphoneKeywords = {
    "headphone",
    "headset",
    "earphone",
    "earbud",
    "airpods",
    "beats",
    "FreeBuds",
    "耳机",
    "耳麦",
    "头戴",
    "入耳",
  }

  for _, keyword in ipairs(headphoneKeywords) do
    if string.find(string.lower(deviceName), string.lower(keyword)) then
      return true
    end
  end

  return false
end

local function showVolumeIndicator()
  local device = hs.audiodevice.defaultOutputDevice()
  local currentVolume = device:volume()

  if currentVolume >= 1 then
    device:setVolume(currentVolume - 1)
    hs.timer.doAfter(0.05, function()
      device:setVolume(currentVolume)
    end)
  else
    device:setVolume(currentVolume + 1)
    hs.timer.doAfter(0.05, function()
      device:setVolume(currentVolume)
    end)
  end
end

local function setVolume(volume)
  hs.audiodevice.defaultOutputDevice():setVolume(volume)
  hs.timer.doAfter(0.1, showVolumeIndicator)
end

local function handleAudioControl()
  local currentSSID, interface, details = wifi.getCurrentSSID(obj.wifiInterface)
  obj.wifiInterface = interface or obj.wifiInterface
  local headphoneConnected = isHeadphoneConnected()

  local ssidChanged = currentSSID ~= obj.lastSSID
  local headphoneStateChanged = headphoneConnected ~= obj.lastHeadphoneState

  if ssidChanged or headphoneStateChanged then
    local wasTrusted = isSSIDTrusted(obj.lastSSID)
    local isTrusted = isSSIDTrusted(currentSSID)

    if headphoneStateChanged then
      if headphoneConnected then
        notifs.headphoneConnected()
        obj.logger.i("Headphone connected, disabling audio control")
      else
        notifs.headphoneDisconnected()
        if isTrusted then
          setVolume(obj.trustedVolume)
          notifs.trustedNetworkActivated()
          obj.logger.i("Headphone disconnected, restored trusted network volume")
        else
          setVolume(obj.untrustedVolume)
          notifs.untrustedNetworkMuted()
          obj.logger.i("Headphone disconnected, muted for untrusted network")
        end
      end
    end

    if currentSSID then
      obj.isSSIDCurrentlyUnavailable = false
    end

    if not currentSSID and not headphoneConnected and not obj.muteWhenSSIDUnknown then
      if not obj.isSSIDCurrentlyUnavailable then
        notifySSIDUnavailable(details, false)
      end
      obj.isSSIDCurrentlyUnavailable = true
      obj.logger.w("Unable to detect current SSID, keep current volume")
      obj.lastSSID = currentSSID
      obj.lastHeadphoneState = headphoneConnected
      return
    end

    if ssidChanged and not headphoneConnected then
      if isTrusted and not wasTrusted then
        setVolume(obj.trustedVolume)
        notifs.wifiConnected(currentSSID)
        notifs.trustedNetworkActivated()
        obj.logger.i("Connected to trusted network: " .. (currentSSID or "Unknown"))
      elseif not isTrusted and wasTrusted then
        setVolume(obj.untrustedVolume)
        notifs.wifiDisconnected(obj.lastSSID)
        notifs.untrustedNetworkMuted()
        obj.logger.i("Connected to untrusted network, audio muted")
      elseif not isTrusted and not wasTrusted then
        setVolume(obj.untrustedVolume)
        obj.logger.i("Switched between untrusted networks, maintaining mute")
      end
    end

    obj.lastSSID = currentSSID
    obj.lastHeadphoneState = headphoneConnected
  end
end

local function handleCaffeinateEvent(eventType)
  if eventType == hs.caffeinate.watcher.systemWillSleep or eventType == hs.caffeinate.watcher.screensDidSleep then
    obj.preSleepVolume = hs.audiodevice.defaultOutputDevice():volume()
    setVolume(obj.untrustedVolume)
    obj.logger.i("System going to sleep or screen off, audio muted")
  elseif eventType == hs.caffeinate.watcher.systemDidWake or eventType == hs.caffeinate.watcher.screensDidWake then
    handleAudioControl()
    obj.logger.i("System wake or screen on, audio control restored")
  elseif eventType == hs.caffeinate.watcher.screensaverDidStart then
    setVolume(obj.untrustedVolume)
    obj.logger.i("Screensaver started, audio muted")
  elseif eventType == hs.caffeinate.watcher.screensaverDidStop then
    handleAudioControl()
    obj.logger.i("Screensaver stopped, audio control restored")
  elseif eventType == hs.caffeinate.watcher.screensDidLock then
    setVolume(obj.untrustedVolume)
    obj.logger.i("Screen locked, audio muted")
  elseif eventType == hs.caffeinate.watcher.screensDidUnlock then
    handleAudioControl()
    obj.logger.i("Screen unlocked, audio control restored")
  elseif eventType == hs.caffeinate.watcher.systemWillPowerOff then
    setVolume(obj.untrustedVolume)
    obj.logger.i("System shutting down or logging out, audio muted")
  end
end

--- AudioControl:start()
--- Method
--- 启动 AudioControl
---
--- Parameters:
---  * None
---
--- Returns:
---  * The AudioControl object
function obj:start()
  self.wifiInterface = wifi.getWiFiInterface(self.wifiInterface)
  if self.wifiInterface then
    self.logger.i("Using WiFi interface: " .. self.wifiInterface)
  else
    self.logger.w("No WiFi interface found")
  end

  local initialSSID, _, initialDetails = wifi.getCurrentSSID(self.wifiInterface)
  if not initialSSID then
    notifySSIDUnavailable(initialDetails, true)
    self.isSSIDCurrentlyUnavailable = true
  else
    self.isSSIDCurrentlyUnavailable = false
  end

  self.wifiWatcher = hs.wifi.watcher.new(handleAudioControl)
  self.wifiWatcher:start()

  self.caffeinateWatcher = hs.caffeinate.watcher.new(handleCaffeinateEvent)
  self.caffeinateWatcher:start()

  local function audioDeviceCallback(event)
    if event and (string.find(event, "dOut") or string.find(event, "dev")) then
      hs.timer.doAfter(0.5, handleAudioControl)
    end
  end

  hs.audiodevice.watcher.setCallback(audioDeviceCallback)
  hs.audiodevice.watcher.start()

  handleAudioControl()

  self.logger.i("AudioControl started")
  return self
end

--- AudioControl:stop()
--- Method
--- 停止 AudioControl
---
--- Parameters:
---  * None
---
--- Returns:
---  * The AudioControl object
function obj:stop()
  if self.wifiWatcher then
    self.wifiWatcher:stop()
    self.wifiWatcher = nil
  end

  if self.caffeinateWatcher then
    self.caffeinateWatcher:stop()
    self.caffeinateWatcher = nil
  end

  hs.audiodevice.watcher.stop()

  self.logger.i("AudioControl stopped")
  return self
end

--- AudioControl:bindHotkeys(mapping)
--- Method
--- 绑定热键
---
--- Parameters:
---  * mapping - 热键映射表
---
--- Returns:
---  * The AudioControl object
function obj:bindHotkeys(mapping)
  local def = {
    toggle_mute = function()
      local device = hs.audiodevice.defaultOutputDevice()
      device:setOutputMuted(not device:outputMuted())
      showVolumeIndicator()
    end,
    show_status = function()
      local currentSSID = (wifi.getCurrentSSID(obj.wifiInterface))
      local headphoneConnected = isHeadphoneConnected()
      local status = string.format(
        "WiFi(%s): %s | Headphone: %s",
        obj.wifiInterface or "?",
        currentSSID or "None",
        headphoneConnected and "Connected" or "Disconnected"
      )
      notifs.statusInfo(status)
    end,
  }
  hs.spoons.bindHotkeysToSpec(def, mapping)
  return self
end

return obj
