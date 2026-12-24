{
  lib,
  ...
}:
{
  options.modules.os.networking.enable = lib.mkEnableOption "Networking diagnostic tools (tcpdump)";
}
