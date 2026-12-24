{ config, lib, ... }:
let
  cfg = config.modules.works.crawler;
in
{
  options.modules.works.crawler.enable = lib.mkEnableOption "media crawlers (gallery-dl / yt-dlp)";

  config = lib.mkIf cfg.enable {
    programs.gallery-dl = {
      enable = true;
      settings = {
        extractor.base-directory = "~/Downloads";
      };
    };

    programs.yt-dlp = {
      enable = true;

      settings = {
        download-archive = "${config.xdg.stateHome}/yt-dlp-archive.log";
      };

      extraConfig = ''
        # settings 序列化不给值加引号：带空格的模板会被拆成 --output 的参数 + 幽灵 URL 输入（exit 1）。
        # 因此 output 模板必须放这里手动加引号。
        --output "%(title)s [%(id)s].%(ext)s"

        --alias get-audio "-f ba --extract-audio --audio-format best --audio-quality 0"
      '';

    };
  };
}
