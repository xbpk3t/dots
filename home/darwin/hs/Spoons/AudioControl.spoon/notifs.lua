local notifs = {}

local baseNotifs = dofile(hs.configdir .. "/Spoons/shared_notifs.lua")

local SPOON_NAME = "AudioControl"

function notifs.sendSuccess(text, withdrawAfter)
  return baseNotifs.sendSuccess(SPOON_NAME, text, withdrawAfter)
end

function notifs.sendError(text, withdrawAfter)
  return baseNotifs.sendError(SPOON_NAME, text, withdrawAfter)
end

function notifs.sendInfo(text, withdrawAfter)
  return baseNotifs.sendInfo(SPOON_NAME, text, withdrawAfter)
end

function notifs.wifiConnected(networkName)
  return notifs.sendInfo("已连接到受信任网络: " .. (networkName or "Unknown"))
end

function notifs.wifiDisconnected(networkName)
  return notifs.sendInfo("已断开连接: " .. (networkName or "Unknown"))
end

function notifs.trustedNetworkActivated()
  return notifs.sendSuccess("受信任网络规则已激活")
end

function notifs.untrustedNetworkMuted()
  return notifs.sendError("不受信任网络 - 音量已静音")
end

function notifs.headphoneConnected()
  return notifs.sendInfo("耳机已连接，音频控制已禁用")
end

function notifs.headphoneDisconnected()
  return notifs.sendInfo("耳机已断开，音频控制已重新启用")
end

function notifs.statusInfo(statusText)
  return notifs.sendInfo("状态: " .. statusText, 5)
end

return notifs
