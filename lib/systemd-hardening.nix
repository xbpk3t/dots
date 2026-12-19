# 手写 systemd unit 共用的最小沙箱基线（nixos + sm 两条轨）。
# 只放各 unit 都成立的键；unit 需要的差异（PrivateTmp/PrivateDevices、
# ProtectHome/NoNewPrivileges、ProtectKernelTunables/Modules、
# RestrictAddressFamilies，以及 capabilities 覆盖）留在各自 serviceConfig 里。
{
  ProtectSystem = "strict";
  ProtectKernelLogs = true;
  ProtectControlGroups = true;
  ProtectClock = true;
  ProtectHostname = true;
  RestrictNamespaces = true;
  RestrictRealtime = true;
  RestrictSUIDSGID = true;
  LockPersonality = true;
  SystemCallArchitectures = "native";
  CapabilityBoundingSet = "";
  AmbientCapabilities = [ ];
}
