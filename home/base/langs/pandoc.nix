{
  config,
  lib,
  ...
}:
let
  cfg = config.modules.langs.pandoc;
in
{

  options.modules.langs.pandoc = with lib; {
    enable = mkEnableOption "pandoc (markdown converter) + md2html/md2pdf/md2docx aliases";
  };

  config = lib.mkIf cfg.enable {
    programs.pandoc = {
      enable = true;

      defaults = {
        metadata = {
          author = "XBPk3T";
          lang = "zh-CN";
        };

        pdf-engine = "xelatex";

        variables = {
          geometry = "margin=1in";
          mainfont = "Times New Roman";
          CJKmainfont = "SimSun";
          linestretch = "1.25";
        };

        filters = [
        ];

        standalone = true;
        table-of-contents = true;
        toc-depth = 3;
        number-sections = true;

        html-q-tags = true;

      };

    };

    programs.zsh.shellAliases = {
      md2html = "pandoc -f markdown -t html5 -o";
      md2pdf = "pandoc -f markdown -t pdf -o";
      md2docx = "pandoc -f markdown -t docx -o";
      html2md = "pandoc -f html -t markdown -o";
    };
  };
}
