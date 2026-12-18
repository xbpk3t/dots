--- === ChromeRunawayWatch ===
---
--- Chrome 失控 renderer 进程 watchdog Spoon
--- 周期性扫描 Chrome renderer CPU，连续多次超过阈值则 kill -9 并 alert
---

local obj = {}
obj.__index = obj

-- Metadata
obj.name = "ChromeRunawayWatch"
obj.version = "1.0.0"
obj.author = "luck"
obj.license = "MIT - https://opensource.org/licenses/MIT"

obj.logger = hs.logger.new("ChromeRunawayWatch")

--- 是否启用
obj.enabled = true
--- 单核 CPU 百分比阈值（ps 的 pcpu，单核 100 为满）；严格大于才计数
obj.cpuThreshold = 90
--- 连续超过阈值的检查次数
obj.sustainedChecks = 3
--- 检查间隔（秒）
obj.checkInterval = 10

local alerts = dofile(hs.configdir .. "/Spoons/shared_alerts.lua")

-- 每个 PID 连续超阈值计数；低于阈值 / 进程消失 / kill 后清零
local counts = {}

-- 解析 `ps -axo pid=,pcpu=,command=` 输出（纯函数，便于 fixture 验证）
local function parsePs(text)
  local entries = {}
  if type(text) ~= "string" then
    return entries
  end
  for line in text:gmatch("[^\r\n]+") do
    local pid, cpu, command = line:match("^%s*(%d+)%s+([%d%.]+)%s+(.+)$")
    if pid and cpu and command then
      local n = tonumber(pid)
      local c = tonumber(cpu)
      if n and c then
        entries[#entries + 1] = { pid = n, cpu = c, command = command }
      end
    end
  end
  return entries
end

-- 是否为目标 Chrome renderer（纯函数）
-- 只认可执行路径位于 Google Chrome.app 内且命令行带完整 --type=renderer 的进程；
-- Helper 应用名带版本代号（如 Aperitif Renderer），不做硬编码。
local function isChromeRenderer(command)
  if type(command) ~= "string" then
    return false
  end
  local isRenderer = command:find("%-%-type=renderer[%s]") ~= nil or command:match("%-%-type=renderer$") ~= nil
  if not isRenderer then
    return false
  end
  local exe = command:match("^(.-) %-%-") or command
  return exe:find("Google Chrome.app/Contents/", 1, true) ~= nil
end

-- 用本轮 ps 条目推进计数（纯判定，便于 fixture 验证）
-- 返回达到 sustainedChecks 的触发列表
local function evaluate(entries, state, cpuThreshold, sustainedChecks)
  local high = {}
  for _, entry in ipairs(entries) do
    if isChromeRenderer(entry.command) and entry.cpu > cpuThreshold then
      high[entry.pid] = entry.cpu
    end
  end

  -- 本轮未超阈值的 PID（含已消失的）重置计数
  for pid in pairs(state) do
    if high[pid] == nil then
      state[pid] = nil
    end
  end

  local triggered = {}
  for pid, cpu in pairs(high) do
    state[pid] = (state[pid] or 0) + 1
    if state[pid] >= sustainedChecks then
      triggered[#triggered + 1] = { pid = pid, cpu = cpu, count = state[pid] }
    end
  end
  table.sort(triggered, function(a, b)
    return a.pid < b.pid
  end)
  return triggered
end

-- 供 fixture 单测直接调用
obj._parsePs = parsePs
obj._isChromeRenderer = isChromeRenderer
obj._evaluate = evaluate

local function handleTrigger(item)
  counts[item.pid] = nil
  local pid = tostring(item.pid)
  local _, ok = hs.execute("kill -9 " .. pid)
  local duration = math.floor(obj.sustainedChecks * obj.checkInterval + 0.5)
  local cpu = math.floor(item.cpu + 0.5)
  if ok then
    obj.logger.w(
      string.format(
        "killed runaway Chrome renderer pid=%s cpu=%d%% sustained=%d checks (%ds)",
        pid,
        cpu,
        item.count,
        duration
      )
    )
    alerts.show(string.format("已终止 Chrome 失控标签页 (PID %s, 持续 %d%% CPU %ds)", pid, cpu, duration), 5)
  else
    obj.logger.e(
      string.format(
        "failed to kill runaway Chrome renderer pid=%s cpu=%d%% sustained=%d checks (%ds)",
        pid,
        cpu,
        item.count,
        duration
      )
    )
    alerts.error(
      string.format("终止 Chrome 失控标签页失败 (PID %s, 持续 %d%% CPU %ds)", pid, cpu, duration),
      5
    )
  end
end

local function checkOnce()
  if not obj.enabled then
    return
  end
  local output, ok = hs.execute("LC_ALL=C ps -axo pid=,pcpu=,command=")
  if not ok or type(output) ~= "string" or output == "" then
    obj.logger.w("ps failed, skipping check")
    return
  end
  local entries = parsePs(output)
  local triggered = evaluate(entries, counts, obj.cpuThreshold, obj.sustainedChecks)
  for _, item in ipairs(triggered) do
    local callOk, err = pcall(handleTrigger, item)
    if not callOk then
      obj.logger.e("handleTrigger error: " .. tostring(err))
    end
  end
end

function obj:checkNow()
  local ok, err = pcall(checkOnce)
  if not ok then
    obj.logger.e("check error: " .. tostring(err))
  end
  return self
end

function obj:start()
  if not self.enabled then
    self.logger.i("ChromeRunawayWatch is disabled, not starting")
    return self
  end
  if self._timer then
    self._timer:stop()
    self._timer = nil
  end
  counts = {}
  self._timer = hs.timer.doEvery(self.checkInterval, function()
    obj:checkNow()
  end)
  -- 同时挂到全局表，防止 timer 被 Lua GC 回收（与 init.lua 约定一致）
  local timers = _G.__hs_timers or {}
  _G.__hs_timers = timers
  timers.chromeRunawayWatch = self._timer
  self.logger.i(
    string.format(
      "started cpuThreshold=%s sustainedChecks=%d checkInterval=%ds",
      tostring(self.cpuThreshold),
      self.sustainedChecks,
      self.checkInterval
    )
  )
  return self
end

function obj:stop()
  if self._timer then
    self._timer:stop()
    self._timer = nil
  end
  if _G.__hs_timers then
    _G.__hs_timers.chromeRunawayWatch = nil
  end
  counts = {}
  self.logger.i("stopped")
  return self
end

function obj:status()
  local tracked = 0
  for _ in pairs(counts) do
    tracked = tracked + 1
  end
  return string.format(
    "ChromeRunawayWatch Status:\n启用: %s\nCPU阈值: %s%%\n连续检查: %d次\n检查间隔: %d秒\n运行中: %s\n跟踪中 PID 数: %d",
    self.enabled and "是" or "否",
    tostring(self.cpuThreshold),
    self.sustainedChecks,
    self.checkInterval,
    self._timer and "是" or "否",
    tracked
  )
end

return obj
