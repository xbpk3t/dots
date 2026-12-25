{
  config,
  lib,
  ...
}:
let
  cfg = config.modules.os.nvim;
in
{
  options.modules.os.nvim = {
    enable = lib.mkEnableOption "Neovim editor";
  };

  config.programs.neovim = lib.mkIf cfg.enable {
    enable = true;

    defaultEditor = false;
    viAlias = false;
    vimAlias = false;
    vimdiffAlias = false;

    # 不启用 Node/Python/Ruby/Perl provider，保持 closure 最小。
    withNodeJs = false;
    withPython3 = false;
    withRuby = false;
    withPerl = false;

    initLua = ''
      vim.g.mapleader = " "
      vim.g.maplocalleader = " "

      vim.opt.number = true
      vim.opt.relativenumber = false
      vim.opt.expandtab = true
      vim.opt.tabstop = 2
      vim.opt.shiftwidth = 2
      vim.opt.clipboard = "unnamedplus"
      vim.opt.wrap = true
      vim.opt.linebreak = true
      vim.opt.breakindent = true
      vim.opt.completeopt = { "menu", "menuone", "noinsert", "noselect" }

      vim.keymap.set("i", "jk", "<Esc>", { desc = "Exit insert mode" })
    '';
  };
}
