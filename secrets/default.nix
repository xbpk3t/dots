{
  config,
  pkgs,
  lib,
  userMeta,
  ...
}:
let
  isSystemConfig = config ? system;
  # neededForUsers 只属于 sops-nix 的 NixOS 模块；nix-darwin 不认这个选项。
  isNixOS = isSystemConfig && pkgs.stdenv.hostPlatform.isLinux;
  inherit (userMeta) username;
  platform = {
    userGroup = if pkgs.stdenv.hostPlatform.isDarwin then "staff" else "users";
    rootGroup = if pkgs.stdenv.hostPlatform.isDarwin then "wheel" else "root";
    homePath = if pkgs.stdenv.hostPlatform.isDarwin then "/Users" else "/home";
  };

  mkUserSecret =
    key:
    {
      inherit key;
      mode = "0400";
    }
    // lib.optionalAttrs isSystemConfig {
      owner = username;
      group = platform.userGroup;
    };

  mkRootSecret =
    key:
    {
      inherit key;
      mode = "0400";
    }
    // lib.optionalAttrs isSystemConfig {
      owner = "root";
      group = platform.rootGroup;
    };
in
{
  sops = {
    defaultSopsFile = ./secrets.yaml;

    age.keyFile =
      if pkgs.stdenv.hostPlatform.isDarwin then
        "${platform.homePath}/${username}/Library/Application Support/sops/age/keys.txt"
      else
        "${platform.homePath}/${username}/.config/sops/age/keys.txt";

    age.sshKeyPaths = [ ];
    gnupg.home = null;

    # 注意这里 lib.mkForce，因为如果不mkForce 仍然会按照默认 空字符串 赋值，导致该配置无效
    # 让 sops-install-secrets 的 LaunchAgent 拿到可用 PATH（需要 getconf）。
    # 仅 macOS 需要：NixOS 走 systemd service（userborn 启用后 useSystemdActivation），
    # sm/Linux 无此问题，用默认 PATH 即可。
    environment = lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
      PATH = lib.mkForce "/usr/bin:/bin:/usr/sbin:/sbin:/run/current-system/sw/bin:/etc/profiles/per-user/${username}/bin";
    };

    secrets = {
      ME_PASS = mkUserSecret "me/pass";
      # neededForUsers 要求 owner=root，且必须在建用户前解密。
      ME_PASS_HASH =
        (mkRootSecret "me/pass_hash") // lib.optionalAttrs isNixOS { neededForUsers = true; };
      ME_PWGEN = mkUserSecret "me/pwgen";
      ME_SK = mkUserSecret "me/sk";

      CF_ACCOUNT = mkUserSecret "cf/account_id";
      CF_ZONE = mkUserSecret "cf/zone_id";

      CF_R2_AK = mkUserSecret "cf/r2/ak";
      CF_R2_SK = mkUserSecret "cf/r2/sk";
      CF_R2_ENDPOINT = mkUserSecret "cf/r2/endpoint";

      CLOUDFLARE_API_TOKEN = mkUserSecret "cf/token/all";

      SSH_GITHUB = mkUserSecret "ssh/github";

      LLM_GATEWAY = mkUserSecret "LLM/Gateway";
      LLM_ANY_TOKEN = mkUserSecret "LLM/AnyRouter";
      OPENCODE_API_KEY = mkUserSecret "LLM/OpenCode";

      PROXY_UUID = mkRootSecret "proxy/UUID";
      PROXY_PRI_KEY = mkRootSecret "proxy/pri_key";
      PROXY_PUB_KEY = mkRootSecret "proxy/pub_key";
      PROXY_ID = mkRootSecret "proxy/id";
      PROXY_PWD = mkRootSecret "proxy/pwd";
      PROXY_FLYINGBIRD = mkRootSecret "proxy/flyingbird";
      PROXY_CLASH_SK = mkRootSecret "proxy/clash_secret";

      SUB_IKUUU = mkRootSecret "proxy/sub/ikuuu";
      SUB_9TI = mkRootSecret "proxy/sub/9ti";

      RESEND_TOKEN = mkUserSecret "resend/pwd";
      GATUS_PUSH_TOKEN = mkRootSecret "gatus/push_token";

      RESTIC_PASSWORD = mkUserSecret "restic/password";

      API_CONTEXT7 = mkUserSecret "API/context7";
      API_LINEAR = mkUserSecret "API/linear";
      GITHUB_TOKEN = mkUserSecret "API/github";
      DOCKER_HUB_TOKEN = mkUserSecret "API/docker_hub";
      API_TAVILY = mkUserSecret "API/tavily";
      API_EXA = mkUserSecret "API/exa";
      API_KEENABLE = mkUserSecret "API/keenable";
      API_TMDB = mkUserSecret "API/tmdb";
      FEISHU_APP_SECRET = mkUserSecret "API/feishu";

      GOOGLE_CLOUD_API_KEY = mkUserSecret "google/cloud";

      AUTIN_KEY = mkUserSecret "atuin/key";

      ACME_CF_ENV = mkUserSecret "acme/cloudflare_env";

      TAILSCALE_API_KEY = mkUserSecret "tailscale/access_key";

      NEZHA_JWT_SK = mkRootSecret "nezha/jwt_sk";
      NEZHA_AGENT_SK = mkRootSecret "nezha/agent_sk";

      # Archon shared PostgreSQL password（dev 上的独立 PG 实例与所有 peers 共用）。
      # 读入口：HM 渲染 ~/.archon/.env 的 DATABASE_URL；dev NixOS setup 服务用 LoadCredential。
      ARCHON_DB_PASSWORD = mkUserSecret "archon/db_password";

    };
  };
}
