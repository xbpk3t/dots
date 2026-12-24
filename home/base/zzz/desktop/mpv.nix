{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.desktop.media.mpv;
  inherit (pkgs.stdenv.hostPlatform) isLinux;
in
{
  options.modules.desktop.media.mpv.enable = lib.mkEnableOption "mpv (with scripts; MPRIS on Linux)";

  config = lib.mkIf cfg.enable {
    programs.mpv = {
      enable = true;

      # ⚠ 不要自己 override package。
      # HM 的 modules/programs/mpv.nix 在 package 保持默认时会自己
      # `pkgs.mpv.override { inherit scripts extraMakeWrapperArgs; }`；
      # 一旦这里写了自定义 package，scripts 就会被 assertion 拦下。

      scripts =
        (with pkgs.mpvScripts; [
          sponsorblock
          modernz
          thumbfast
          mpv-image-viewer.image-positioning
        ])
        ++ lib.optionals isLinux [ pkgs.mpvScripts.mpris ];

      config = {
        osc = "no";
        border = "no";

        force-window = true;
        save-position-on-quit = true;
        save-watch-history = "yes";
        stop-screensaver = "yes";
        cursor-autohide = 100;
        volume-max = 200;
        reset-on-next-file = "video-zoom,panscan,video-unscaled,video-rotate,video-align-x,video-align-y";

        hwdec = "auto-safe";
        vo = "gpu-next";
        profile = "gpu-hq";

        ao = if isLinux then "pipewire,alsa" else "coreaudio";

        ytdl-format = "bestvideo+bestaudio";

        alang = "zh,en,jpn";
        slang = "zh,en";

        screenshot-directory = "${config.xdg.userDirs.pictures}/Screenshots";
        screenshot-format = "png";
        screenshot-png-compression = 4;
        screenshot-template = "%x/screenshot-%F-T%wH.%wM.%wS-F%{estimated-frame-number}";
        screenshot-tag-colorspace = "yes";
        screenshot-high-bit-depth = "yes";

      };

      bindings = {
        "AXIS_UP" = "add volume 2";
        "AXIS_DOWN" = "add volume -2";
        "Shift+UP" = "add volume 10";
        "Shift+DOWN" = "add volume -10";

        "Shift+RIGHT" = "frame-step";
        "Shift+LEFT" = "frame-back-step";

        "e" = "add sub-delay +0.042";
        "w" = "add sub-delay -0.042";

        "b" = "add audio-delay +0.042";
        "n" = "add audio-delay -0.042";

        "a" = "cycle-values video-aspect-override \"16:9\" \"4:3\" \"2.35:1\" \"-1\"";

        "y" = "cycle deband";

        MBTN_RIGHT = "script-binding drag-to-pan";
      };

      profiles = {
        image = {
          profile-cond = ''p["current-tracks/video"] and p["current-tracks/video"].image and not p["current-tracks/video"].albumart'';
          profile-restore = "copy-equal";
          video-unscaled = "yes";
          loop-file = "inf";
          image-display-duration = "inf";
          title = "\${media-title} [\${?width:\${width}x\${height}}]";
        };

        video = {
          profile-cond = ''p["current-tracks/video"] and not p["current-tracks/video"].image'';
          profile-restore = "copy-equal";
        };
      };

      scriptOpts.modernz = {
        idlescreen = "no";
        ontop_button = "no";
        speed_button = "yes";
        info_button = "no";
        fullscreen_button = "no";
        hover_effect = "color";
      };
    };
  };
}
