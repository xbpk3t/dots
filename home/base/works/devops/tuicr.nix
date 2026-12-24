{
  config,
  editorMeta,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.works.devops.git.tuicr;
in
{
  config = lib.mkIf cfg.enable {

    xdg.configFile."tuicr/config.toml".source = (pkgs.formats.toml { }).generate "tuicr-config.toml" {
      theme = "catppuccin-mocha";
      diff_view = "side-by-side";
      ignore_whitespace = false;
      editor = editorMeta.command;
      leader = ";";
      show_pr_checks = true;
      no_update_check = true;

      forge = {
        pr_search = "review-requested:@me draft:false";
      };

      export = {
        intro = "逐条处理下列 file:line 意见。行号是评审时的行号，可能已随代码漂移；过时的条目说明原因并跳过，不要硬改。";
        legend = true;
      };

      comment_types = [
        {
          id = "issue";
          definition = "blocking problem to fix first";
          color = "red";
        }
        {
          id = "suggestion";
          definition = "consider implementing, or say why not";
          color = "yellow";
        }
        {
          id = "note";
          definition = "answer or acknowledge";
          color = "blue";
        }
        {
          id = "praise";
          definition = "no action required";
          color = "green";
        }
      ];
    };
  };
}
