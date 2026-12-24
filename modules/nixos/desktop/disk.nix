{ userMeta, ... }:
let
  inherit (userMeta) mail;
in
{
  boot.supportedFilesystems = [ "exfat" ];

  security.sudo.keepTerminfo = true;

  services = {
    fstrim.enable = true;

    smartd = {
      enable = true;
      autodetect = true;
      notifications.mail = {
        enable = true;
        recipient = mail;
      };
    };
  };
}
