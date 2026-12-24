local alerts = {}

local COMPACT_STYLE = hs.fnutils.copy(hs.alert.defaultStyle)
COMPACT_STYLE.textSize = 12
COMPACT_STYLE.radius = 8

local SUCCESS_STYLE = hs.fnutils.copy(COMPACT_STYLE)
SUCCESS_STYLE.fillColor = { red = 0.12, green = 0.48, blue = 0.22, alpha = 0.90 }

local ERROR_STYLE = hs.fnutils.copy(COMPACT_STYLE)
ERROR_STYLE.fillColor = { red = 0.62, green = 0.16, blue = 0.16, alpha = 0.92 }

local INFO_STYLE = hs.fnutils.copy(COMPACT_STYLE)
INFO_STYLE.fillColor = { red = 0.18, green = 0.18, blue = 0.22, alpha = 0.88 }

local DEFAULT_DURATION = 3

local function _show(text, style, screen, duration)
  if not text or text == "" then
    return nil
  end
  local ok, id = pcall(hs.alert.show, text, style or COMPACT_STYLE, screen, duration or DEFAULT_DURATION)
  if not ok then
    print(string.format("Alert 显示失败: %s", tostring(text)))
    return nil
  end
  return id
end

--- alerts.show(text, duration?, screen?)
--- 默认 compact alert（无颜色偏移）
function alerts.show(text, duration, screen)
  return _show(text, COMPACT_STYLE, screen, duration)
end

--- alerts.success(text, duration?, screen?)
--- 绿色底，操作成功时使用
function alerts.success(text, duration, screen)
  return _show(text, SUCCESS_STYLE, screen, duration)
end

--- alerts.error(text, duration?, screen?)
--- 红色底，操作失败或错误时使用
function alerts.error(text, duration, screen)
  return _show(text, ERROR_STYLE, screen, duration)
end

--- alerts.info(text, duration?, screen?)
--- 灰色底，中性信息提示
function alerts.info(text, duration, screen)
  return _show(text, INFO_STYLE, screen, duration)
end

return alerts
