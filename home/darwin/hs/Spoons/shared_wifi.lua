local wifi = {}

function wifi.normalizeSSID(ssid)
  if not ssid then
    return nil
  end
  local normalized = tostring(ssid):gsub("^%s+", ""):gsub("%s+$", "")
  if normalized == "" then
    return nil
  end
  return normalized
end

function wifi.getWiFiInterface(preferredInterface)
  if preferredInterface and preferredInterface ~= "" then
    return preferredInterface
  end
  local interfaces = hs.wifi.interfaces() or {}
  return interfaces[1]
end

function wifi.getCurrentSSID(preferredInterface)
  local interface = wifi.getWiFiInterface(preferredInterface)
  if not interface then
    return nil, nil, {}
  end

  local ssid = wifi.normalizeSSID(hs.wifi.currentNetwork(interface))
  local details = hs.wifi.interfaceDetails(interface) or {}

  if ssid then
    return ssid, interface, details
  end

  return wifi.normalizeSSID(details.ssid), interface, details
end

-- Location Services 的英文路径提示（用于通知文案复用）
-- 因为hs必须要开启location权限，才能访问到当前wifi名
function wifi.locationServicesHint()
  return "System Settings -> Privacy & Security -> Location Services"
end

return wifi
