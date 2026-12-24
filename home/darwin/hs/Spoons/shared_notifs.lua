local notifs = {}

local DEFAULT_WITHDRAW_AFTER = 3
local SUCCESS_SOUND = "Glass"
local ERROR_SOUND = "Basso"

local function _sendNotification(title, text, withdrawAfter, soundName)
  withdrawAfter = withdrawAfter or DEFAULT_WITHDRAW_AFTER

  local notification = hs.notify.new({
    title = title or "通知",
    informativeText = text or "",
    withdrawAfter = withdrawAfter,
  })

  if soundName then
    notification:soundName(soundName)
  end

  local success = pcall(function()
    notification:send()
  end)

  if not success then
    print("通知发送失败: " .. title .. " - " .. text)
    print("📢 " .. title .. ": " .. text)
  end

  return success
end

function notifs.sendNotification(title, text, withdrawAfter, soundName)
  return _sendNotification(title, text, withdrawAfter, soundName)
end

function notifs.sendDefaultNotification(title, text, soundName)
  return _sendNotification(title, text, DEFAULT_WITHDRAW_AFTER, soundName)
end

function notifs.sendSuccess(title, text, withdrawAfter)
  return _sendNotification(title, text, withdrawAfter, SUCCESS_SOUND)
end

function notifs.sendError(title, text, withdrawAfter)
  return _sendNotification(title, text, withdrawAfter, ERROR_SOUND)
end

function notifs.sendInfo(title, text, withdrawAfter)
  return _sendNotification(title, text, withdrawAfter, nil)
end

return notifs
