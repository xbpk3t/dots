{
  config,
  lib,
  ...
}:
let
  cfg = config.modules.infra.cloud-platform.cloudflare;
in
{
  config = lib.mkIf cfg.enable {
    # zsh-completions also ships a Cloud Foundry `_cf`; hiPrio（已应用到 facts leaf
    # infra.cloud-platform.cloudflare）让 cf 自己的 zsh completion 在 buildEnv 冲突中胜出。

    home.sessionVariables = {
      # Cloudflare CLI / Terraform / provider 统一使用的标准变量名。
      CLOUDFLARE_ACCOUNT_ID = "$(cat ${config.sops.secrets.CF_ACCOUNT.path})";
      CLOUDFLARE_ZONE_ID = "$(cat ${config.sops.secrets.CF_ZONE.path})";
      CLOUDFLARE_API_TOKEN = "$(cat ${config.sops.secrets.CLOUDFLARE_API_TOKEN.path})";

      # R2 的 S3 兼容凭据；Taskfile 在调用 Terraform backend / rclone 时再映射到 AWS_*。
      R2_ACCESS_KEY_ID = "$(cat ${config.sops.secrets.CF_R2_AK.path})";
      R2_SECRET_ACCESS_KEY = "$(cat ${config.sops.secrets.CF_R2_SK.path})";
      R2_ENDPOINT_URL = "https://$(cat ${config.sops.secrets.CF_ACCOUNT.path}).r2.cloudflarestorage.com";

      # cf 的匿名遥测默认开启，与仓库其它工具保持一致关掉。
      CF_SEND_TELEMETRY = "false";
    };
  };
}
