# macOS 隐私 / Apple Intelligence / Siri / 第三方后台项。
#
# 分两层：
# 1. 普通用户 defaults（Siri、Apple Intelligence Report 等）。
# 2. 必须走 configuration profile 的部分：
#    - Apple Intelligence / Siri / 隐私类限制（MDM restriction 的 `allow*` 键）；
#    - com.apple.universalaccess 受 TCC 保护，命令行 `defaults write` 直接报
#      "Could not write domain com.apple.universalaccess"，只能由 profile 的
#      Forced preferences 写入。
#    profile 生成到 /etc/dots/privacy.mobileconfig，需要用户在系统设置里批准：
#      open /etc/dots/privacy.mobileconfig
#    （重装/更新后需重新批准同 identifier 的 profile。）
{
  config,
  lib,
  ...
}:
let
  profileId = "io.github.xbpk3t.dots.privacy";

  # 指向 Apple CDN 上不存在的目录：阻止已禁用的 Apple Intelligence 模型资产再次下载，
  # 避免后台反复下载/校验耗电（做法同 omalahore/RemoveMacAI）。
  blockedModelURL = "https://updates.cdn-apple.com/dots-privacy-blocked/";

  restrictions = {
    allowAssistant = false;
    allowAssistantWhileLocked = false;
    allowSiriAI = false;
    allowSiriServerLogging = false;
    allowExternalIntelligenceIntegrations = false;
    allowExternalIntelligenceIntegrationsSignIn = false;
    allowWritingTools = false;
    allowGenmoji = false;
    allowImagePlayground = false;
    allowMailSummary = false;
    allowMailSmartReplies = false;
    allowSafariSummary = false;
    allowNotesTranscriptionSummary = false;
    allowNotesTranscription = false;
    allowAppleIntelligenceReport = false;
    allowVisualIntelligenceSummary = false;
    allowSpotlightInternetResults = false;
    allowDiagnosticSubmission = false;
    allowApplePersonalizedAdvertising = false;
    allowGameCenter = false;
    allowiPhoneMirroring = false;
    # 不用的 Apple 内容服务全关
    allowiTunes = false;
    allowMusicService = false;
    allowRadioService = false;
    allowBookstore = false;
    allowPodcasts = false;
    allowNews = false;
  };

  # Profile 强制偏好（Forced.mcx_preference_settings）。
  # UUID 由固定 identifier 派生，保持稳定，重装 profile 时覆盖旧版。
  forcedPreferences = [
    {
      domain = "com.apple.universalaccess";
      uuid = "138E5864-854C-58CA-964C-D5B4D9523B8D";
      settings = {
        # 把 NSVisualEffectView 材质换成纯色、菜单栏/Dock 变实色：减少玻璃模糊合成。
        reduceTransparency = true;
        # 减少窗口/切屏动画。
        reduceMotion = true;
      };
    }
    {
      domain = "com.apple.assistant.support";
      uuid = "C757B23C-0AC4-5F8D-9575-7BF2635901C4";
      settings = {
        "Assistant Enabled" = false;
        "Siri Data Sharing Opt-In Status" = 2;
        "Search Queries Data Sharing Status" = 2;
      };
    }
    {
      domain = "com.apple.Siri";
      uuid = "027D06B1-14EF-5397-9B1A-68A724478151";
      settings = {
        StatusMenuVisible = false;
        VoiceTriggerUserEnabled = false;
      };
    }
    {
      domain = "com.apple.AppleIntelligenceReport";
      uuid = "8FE301AB-00C3-5153-A337-196C14CEE02C";
      settings = {
        # 0 = off（900 = 15 分钟，604800 = 7 天）
        reportDuration = 0;
      };
    }
    {
      domain = "group.com.apple.mail";
      uuid = "7F7104B7-953F-5CD3-A953-B59B6904787B";
      settings = {
        DisableAutomaticMessageSummarization = true;
        PersonalizedSmartReplies = false;
      };
    }
    {
      domain = "group.com.apple.usernoted";
      uuid = "C1D880BC-DAA3-519B-9B7E-C5F3279B861A";
      settings = {
        summarize_previews = false;
      };
    }
    {
      domain = "com.apple.MobileSMS";
      uuid = "B1B47E52-D0C1-592F-BFC7-2E7F029C4F93";
      settings = {
        messageSummarizationEnabled = false;
      };
    }
    {
      domain = ".GlobalPreferences";
      uuid = "A6FC2BA7-903F-555D-8C6D-5175713EFB52";
      settings = {
        # 关闭行内文本预测（Apple Intelligence 相关）
        NSAutomaticInlinePredictionEnabled = false;
      };
    }
    {
      domain = "com.apple.spatialphotosrelive";
      uuid = "A2176A97-0B63-5844-BE20-3D551814A37C";
      settings = {
        LocallyDisabled = true;
      };
    }
    {
      domain = "com.apple.lookup.shared";
      uuid = "B800FB94-0DB8-5837-9776-ADA51D71C020";
      settings = {
        LookupSuggestionsDisabled = true;
      };
    }
    {
      domain = "com.apple.Safari";
      uuid = "39C8064C-9125-5545-9C1F-B9404E62B94E";
      settings = {
        UniversalSearchEnabled = false;
        SuppressSearchSuggestions = true;
      };
    }
    {
      domain = "com.apple.MobileAsset";
      uuid = "74781B92-AFE2-5FCC-9297-59AE6240AB98";
      settings = {
        "DownloadServerBaseURLOverride-com.apple.MobileAsset.UAF.FM.GenerativeModels" = blockedModelURL;
        "DownloadServerBaseURLOverride-com.apple.MobileAsset.UAF.FM.Visual" = blockedModelURL;
        "DownloadServerBaseURLOverride-com.apple.MobileAsset.UAF.FM.CodeLM" = blockedModelURL;
        "DownloadServerBaseURLOverride-com.apple.MobileAsset.UAF.Photos.MagicCleanup" = blockedModelURL;
        "DownloadServerBaseURLOverride-com.apple.MobileAsset.UAF.Photos.SpatialPhotosRelive" =
          blockedModelURL;
      };
    }
  ];

  # TCC（Full Disk Access）固定授权：Herdr Core 及其子进程（bash/claude）继承 FDA；
  # Alfred 修复 Full Disk Access。CodeRequirement 取自 `codesign -d -r-`。
  tccPayload = {
    PayloadType = "com.apple.TCC.configuration-profile-policy";
    PayloadVersion = 1;
    PayloadIdentifier = "${profileId}.tcc";
    PayloadUUID = "4B1ED8AA-5769-5CA7-8C5D-499D5B2C07DB";
    PayloadDisplayName = "TCC (Full Disk Access)";
    Services.SystemPolicyAllFiles = [
      {
        Identifier = "dev.herdr.core";
        IdentifierType = "bundleID";
        CodeRequirement = ''identifier "dev.herdr.core" and anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] /* exists */ and certificate leaf[field.1.2.840.113635.100.6.1.13] /* exists */ and certificate leaf[subject.OU] = "2W9652Q7QR"'';
        StaticCode = false;
        Authorization = "Allow";
        Comment = "Herdr Core (shell/claude inherit FDA)";
      }
      {
        Identifier = "com.runningwithcrayons.Alfred";
        IdentifierType = "bundleID";
        CodeRequirement = ''anchor apple generic and identifier "com.runningwithcrayons.Alfred" and (certificate leaf[field.1.2.840.113635.100.6.1.9] /* exists */ or certificate 1[field.1.2.840.113635.100.6.2.6] /* exists */ and certificate leaf[field.1.2.840.113635.100.6.1.13] /* exists */ and certificate leaf[subject.OU] = "XZZXE9SED4")'';
        StaticCode = false;
        Authorization = "Allow";
        Comment = "Alfred 5";
      }
    ];
  };

  mkForcedPayload = p: {
    PayloadType = "com.apple.ManagedClient.preferences";
    PayloadVersion = 1;
    PayloadIdentifier = "${profileId}.prefs.${p.domain}";
    PayloadUUID = p.uuid;
    PayloadDisplayName = "Forced settings: ${p.domain}";
    PayloadContent = {
      ${p.domain} = {
        Forced = [
          {
            mcx_preference_settings = p.settings;
          }
        ];
      };
    };
  };

  profile = {
    PayloadType = "Configuration";
    PayloadVersion = 1;
    PayloadIdentifier = profileId;
    PayloadUUID = "65982F86-0B9D-52E4-8E81-8B459AE66867";
    PayloadDisplayName = "dots privacy";
    PayloadDescription = "Turns off Apple Intelligence, Siri and related background/privacy features, enforces Reduce Transparency / Reduce Motion, and grants Full Disk Access to Herdr Core and Alfred. Remove this profile to undo.";
    PayloadOrganization = "dots";
    PayloadScope = "System";
    PayloadRemovalDisallowed = false;
    PayloadContent = [
      (
        {
          PayloadType = "com.apple.applicationaccess";
          PayloadVersion = 1;
          PayloadIdentifier = "${profileId}.restrictions";
          PayloadUUID = "704A33A7-6557-523E-9D98-50BC844B6E72";
          PayloadDisplayName = "Restrictions";
        }
        // restrictions
      )
      tccPayload
    ]
    ++ map mkForcedPayload forcedPreferences;
  };
in
{
  system.defaults.CustomUserPreferences = {
    # Siri / Apple Intelligence 普通用户 defaults（profile 安装后会被强制锁定）
    "com.apple.assistant.support" = {
      "Assistant Enabled" = false;
    };
    "com.apple.Siri" = {
      StatusMenuVisible = false;
      UserHasDeclinedEnable = true;
    };
    "com.apple.AppleIntelligenceReport" = {
      # 0 = off；与手动关闭后的实际值对齐
      reportDuration = 0;
    };
  };

  environment.etc."dots/privacy.mobileconfig".text = lib.generators.toPlist {
    escape = true;
  } profile;

  # 第三方后台更新项：Google Keystone/Updater（Chrome 装）。用 launchctl disable 持久关闭，
  # 并 bootout 当前实例；Chrome 更新重装后再次 switch 会重新禁用。
  # 备注：nix-darwin 26.11 自定义 activationScripts 名不会被渲染进 activate，必须挂 extraActivation。
  system.activationScripts.extraActivation.text = lib.mkAfter ''
    _dotsprivacy_user=${lib.escapeShellArg config.system.primaryUser}
    _dotsprivacy_uid="$(/usr/bin/id -u -- "$_dotsprivacy_user")"
    for _dotsprivacy_label in \
      com.google.GoogleUpdater.wake \
      com.google.keystone.agent \
      com.google.keystone.xpcservice; do
      /bin/launchctl asuser "$_dotsprivacy_uid" /usr/bin/sudo --user="$_dotsprivacy_user" -- \
        /bin/launchctl disable "gui/$_dotsprivacy_uid/$_dotsprivacy_label" >/dev/null 2>&1 || true
      /bin/launchctl asuser "$_dotsprivacy_uid" /usr/bin/sudo --user="$_dotsprivacy_user" -- \
        /bin/launchctl bootout "gui/$_dotsprivacy_uid/$_dotsprivacy_label" >/dev/null 2>&1 || true
    done
  '';
}
