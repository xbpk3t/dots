local obj = {}
obj.__index = obj

obj.name = "Hotkeys"
obj.version = "1.0.0"
obj.author = "Your Name <your.email@example.com>"
obj.homepage = "https://github.com/your-repo/Hotkeys.spoon"
obj.license = "MIT - https://opensource.org/licenses/MIT"

obj.logger = hs.logger.new("Hotkeys")

local alerts = dofile(hs.configdir .. "/Spoons/shared_alerts.lua")

obj._hotkeys = {}

obj._config = {
  chrome = {
    enabled = true,
  },
}

obj._chrome = {
  tabHistory = {},
  watcher = nil,
}

local appHotkeys = {
  { key = "1", bundleID = "com.apple.finder", label = "Finder" },
  { key = "2", bundleID = "com.google.Chrome", label = "Chrome" },
  { key = "3", bundleID = "dev.zed.Zed", label = "Zed" },
  { key = "0", bundleID = "dev.herdr.app", label = "Herdr" },
}

local function launchApp(bundleID, label)
  return function()
    local ok, err = hs.application.launchOrFocusByBundleID(bundleID)
    if not ok then
      alerts.error("无法启动 " .. label)
      obj.logger.e("launchOrFocus failed for " .. bundleID .. ": " .. tostring(err))
    end
  end
end

local function chromeTabToMarkdownLink()
  if not obj._config.chrome.enabled then
    return
  end

  hs.application.launchOrFocusByBundleID("com.google.Chrome")

  local title, url, lastResult
  for attempt = 1, 20 do
    local ok, result = hs.osascript.applescript([[
      tell application "Google Chrome"
        if it is running then
          set tabTitle to title of active tab of front window
          set tabURL to URL of active tab of front window
          return tabTitle & "\t" & tabURL
        end if
      end tell
    ]])
    if ok and result then
      lastResult = result
      title, url = result:match("^(.-)\t(.+)$")
      if title and url then
        break
      end
    end
    if attempt < 20 then
      hs.timer.usleep(100000)
    end
  end

  if not title or not url then
    if lastResult then
      alerts.error("无法获取标签页信息")
      obj.logger.e("Failed to parse Chrome tab info: " .. tostring(lastResult))
    else
      alerts.error("Chrome 未运行或无活动标签页")
      obj.logger.w("Chrome not running or no active tab")
    end
    return
  end

  obj.logger.i("Raw AppleScript result: " .. tostring(lastResult))

  local markdownLink = "[" .. title .. "](" .. url .. ")"
  hs.pasteboard.setContents(markdownLink)
  alerts.success("已复制 Markdown 链接")
  obj.logger.i("Copied markdown link: " .. markdownLink)
end

local function chromeToggleRecentTab()
  if not obj._config.chrome.enabled then
    return
  end
  local frontApp = hs.application.frontmostApplication()
  if not frontApp or frontApp:bundleID() ~= "com.google.Chrome" then
    return
  end

  local chrome = hs.application.get("com.google.Chrome")
  if not chrome then
    return
  end

  local ok, result = hs.osascript.applescript([[
    tell application "Google Chrome"
      if it is running then
        set winId to id of front window
        set activeIdx to active tab index of front window
        set tabCount to count of tabs of front window
        return winId & "\t" & activeIdx & "\t" & tabCount
      end if
    end tell
  ]])

  if not ok or not result then
    return
  end

  local winId, activeIdx, tabCount = result:match("^(%-?%d+)\t(%d+)\t(%d+)$")
  if not winId or not activeIdx or not tabCount then
    obj.logger.e("Failed to parse Chrome tab info: " .. tostring(result))
    return
  end

  winId = tonumber(winId)
  activeIdx = tonumber(activeIdx)
  tabCount = tonumber(tabCount)

  if tabCount < 2 then
    return
  end

  local prevIdx = obj._chrome.tabHistory[winId]
  local targetIdx

  if prevIdx then
    targetIdx = prevIdx
  else
    targetIdx = tabCount
    obj.logger.d("Chrome recent tabs: first press, no history, jumping to tab " .. tabCount)
  end

  local setOk, setErr = hs.osascript.applescript(string.format(
    [[
    tell application "Google Chrome"
      set active tab index of front window to %d
    end tell
  ]],
    targetIdx
  ))

  if not setOk then
    obj.logger.w(
      "Chrome recent tabs: failed to set tab "
        .. targetIdx
        .. " (tab may have been closed), resetting history for window "
        .. winId
    )
    obj._chrome.tabHistory[winId] = nil
    return
  end

  obj._chrome.tabHistory[winId] = activeIdx

  obj.logger.i("Chrome recent tabs: " .. activeIdx .. " ↔ " .. targetIdx .. " (window " .. winId .. ")")
end

local function chromeWatcherCallback(appName, eventType, app)
  if appName ~= "Google Chrome" then
    return
  end
  if eventType == hs.application.watcher.terminated then
    obj._chrome.tabHistory = {}
    obj.logger.i("Chrome terminated, cleared tab history")
  elseif eventType == hs.application.watcher.activated then
    if obj._hkRecent then
      obj._hkRecent:enable()
      obj.logger.d("⌘E hotkey enabled (Chrome activated)")
    end
  elseif eventType == hs.application.watcher.deactivated then
    if obj._hkRecent then
      obj._hkRecent:disable()
      obj.logger.d("⌘E hotkey disabled (Chrome deactivated)")
    end
  end
end

--- Hotkeys:start()
--- Method
--- 启动 Hotkeys，绑定所有热键
---
--- Parameters:
---  * None
---
--- Returns:
---  * The Hotkeys object
function obj:start()
  for _, app in ipairs(appHotkeys) do
    local hk = hs.hotkey.new("cmd", app.key, launchApp(app.bundleID, app.label))
    hk:enable()
    table.insert(self._hotkeys, hk)
  end

  if obj._config.chrome.enabled then
    local hk = hs.hotkey.new("cmd shift", "d", chromeTabToMarkdownLink)
    hk:enable()
    table.insert(self._hotkeys, hk)

    local hkRecent = hs.hotkey.new("cmd", "e", chromeToggleRecentTab)
    table.insert(self._hotkeys, hkRecent)
    obj._hkRecent = hkRecent

    if obj._chrome.watcher then
      obj._chrome.watcher:stop()
    end
    obj._chrome.watcher = hs.application.watcher.new(chromeWatcherCallback)
    obj._chrome.watcher:start()
  end

  if obj._config.chrome.enabled and obj._hkRecent then
    local frontApp = hs.application.frontmostApplication()
    if frontApp and frontApp:bundleID() == "com.google.Chrome" then
      obj._hkRecent:enable()
      obj.logger.d("⌘E hotkey enabled (Chrome already frontmost at start)")
    end
  end

  self.logger.i("Hotkeys started, " .. #self._hotkeys .. " hotkeys bound")
  return self
end

--- Hotkeys:stop()
--- Method
--- 停止 Hotkeys，解绑所有热键
---
--- Parameters:
---  * None
---
--- Returns:
---  * The Hotkeys object
function obj:stop()
  for _, hk in ipairs(self._hotkeys) do
    hk:disable()
  end
  self._hotkeys = {}

  if obj._chrome.watcher then
    obj._chrome.watcher:stop()
    obj._chrome.watcher = nil
  end

  obj._hkRecent = nil
  obj._chrome.tabHistory = {}
  self.logger.i("Hotkeys stopped")
  return self
end

return obj
