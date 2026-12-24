# SSH agent 的边界（重要）：
#   - GNOME 会话用 gcr-ssh-agent，在 modules/nixos/desktop/gnome.nix 开启；
#   - gcr-ssh-agent 与 programs.ssh.startAgent 互斥（nixpkgs 有 assertion），
#     所以这里绝不设 startAgent，否则整个求值会失败。
{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.modules.desktop.security;
in
{
  options.modules.desktop.security = {
    enable = lib.mkEnableOption "desktop security conveniences (gpg-agent / seahorse)";

    gpgAgent.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        GnuPG agent with a pinentry GUI. Required for git commit signing and
        for decrypting sops secrets from a graphical session.
      '';
    };

    seahorse.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "GNOME keyring GUI (seahorse) for inspecting stored keys.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.gnupg.agent = lib.mkIf cfg.gpgAgent.enable {
      enable = true;
      pinentryPackage = lib.mkDefault pkgs.pinentry-gnome3;
      enableSSHSupport = false;
      settings.default-cache-ttl = 4 * 60 * 60;
    };

    programs.seahorse.enable = lib.mkIf cfg.seahorse.enable true;
  };
}
