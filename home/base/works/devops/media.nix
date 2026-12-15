{
  config,
  lib,
  mylib,
  pkgs,
  ...
}:
let
  cfg = config.modules.devops.media;
  g = mylib.pkgsMeta { inherit pkgs; };
in
{
  options.modules.devops.media.enable =
    lib.mkEnableOption "media processing tools (ffmpeg / imagemagick / libwebp / exiftool)";

  config = lib.mkIf cfg.enable {
    home.packages = g.os.images-cli.tools;
  };
}
