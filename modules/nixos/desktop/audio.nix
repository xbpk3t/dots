{ lib, config, ... }:
let
  cfg = config.modules.desktop.audio;
in
{
  options.modules.desktop.audio.enable = lib.mkEnableOption "PipeWire audio stack + rtkit";

  config = lib.mkIf cfg.enable {
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
      jack.enable = true;
      wireplumber.enable = true;
    };

    security.rtkit.enable = true;

    services.pulseaudio.enable = false;
  };
}
