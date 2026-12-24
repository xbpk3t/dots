{
  pkgs,
  lib,
  config,
  inputs,
  ...
}:
let
  cfg = config.modules.desktop.fcitx5;

  # WowType 注册进 fcitx5 的输入法名取自 addon 的 [InputMethod] Name，是大写的 `WowType`
  # （<https://github.com/Gloridust/WowType/blob/main/fcitx5-addon/conf/wowtype.conf.in>），
  # 和包名/插件名 wowtype 不是同一个字符串；写错不会报错，只是输入法列表里没有它。
  defaultIm = if cfg.wowtype.enable then "WowType" else "pinyin";
in
{
  imports = [
    inputs.msime.nixosModules.default
  ];

  options.modules.desktop.fcitx5 = {
    enable = lib.mkEnableOption "fcitx5 input method framework (Wayland frontend + declarative profile)";

    wowtype.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        用 WowType（微信输入法风格的拼音引擎）作为默认输入法，而不是 fcitx5 自带的 pinyin。
        WowType 是 fcitx5 的一个 addon（自带引擎、雾凇词库、整句模型，纯离线），关掉它即回到 pinyin。
        它需要 graphical 会话，所以开关放在 desktop 层而不是 base/i18n 层。
      '';
    };

    msime.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        额外装上 msime（水杉输入法）：和 WowType 并列的另一个 fcitx5 引擎，
        候选旁给英文释义/读音，另带在线联想、语音、剪贴板三个 socket 激活的 provider 用户服务。
        默认关：一台桌面不需要两个中文引擎，它的 closure 也明显更重。
        打开后 `MSIME` 会进输入法组（默认输入法仍是 WowType），设置入口是 `msime-linux-settings`。
      '';
    };
  };

  config = lib.mkMerge [
    {
      assertions = [
        {
          assertion = !cfg.msime.enable || cfg.enable;
          message = "modules.desktop.fcitx5.msime.enable 需要同时打开 modules.desktop.fcitx5.enable";
        }
      ];
    }

    (lib.mkIf cfg.enable {
      # msime 的模块会自己往 i18n.inputMethod.fcitx5.addons 里添它的包
      # （两边的 addons 是 list option，直接合并），所以这里只转开关。
      programs.msime.enable = cfg.msime.enable;

      i18n.inputMethod = {
        enable = true;
        type = "fcitx5";

        fcitx5 = {
          waylandFrontend = true;

          addons = [
            # fcitx5-chinese-addons 不只是 pinyin：下面的 punctuation（中文标点）、quickphrase 等
            # addon 也在里面，所以就算 WowType 当了默认引擎也要装。
            pkgs.qt6Packages.fcitx5-chinese-addons
            pkgs.fcitx5-pinyin-zhwiki
          ]
          ++ lib.optional cfg.wowtype.enable pkgs.wowtype;

          settings = {
            inputMethod = {
              GroupOrder = {
                "0" = "Default";
              };
              "Groups/0" = {
                Name = "Default";
                "Default Layout" = "us";
                DefaultIM = defaultIm;
              };
              "Groups/0/Items/0" = {
                Name = "keyboard-us";
                Layout = "";
              };
              "Groups/0/Items/1" = {
                Name = defaultIm;
                Layout = "";
              };
            }
            // lib.optionalAttrs cfg.msime.enable {
              # MSIME 的 addon 里 [InputMethod] Name 也是大写（platforms/linux/fcitx5/msime-inputmethod.conf）。
              "Groups/0/Items/2" = {
                Name = "MSIME";
                Layout = "";
              };
            };

            addons = {
              punctuation = {
                globalSection = {
                  HalfWidthPuncAfterLetterOrNumber = "False";
                  TypePairedPunctuationsTogether = "False";
                  Enabled = "True";
                };
                sections.Hotkey."0" = "Control+period";
              };

              chttrans = {
                globalSection = {
                  Enabled = "False";
                };
                # 很重要，用来移除默认的 Ctrl+Shift+F 这个用来切换简繁中文的快捷键（以避免不小心切换到繁体中文）
                sections.Hotkey."0" = "";
              };

              # 这一段是 fcitx5 自带 pinyin 的设置（双拼自然码、云拼音、页大小等），
              # 只在 modules.desktop.fcitx5.wowtype.enable = false、回退到 pinyin 时才生效：
              # WowType 用自己的 ~/.config/fcitx5/conf/wowtype.conf，无云拼音，双拼也由它自己的设置界面选。
              pinyin = {
                globalSection = {
                  ShuangpinProfile = "Ziranma";
                  ShowShuangpinMode = "True";
                  PageSize = 7;
                  SpellEnabled = "False";
                  SymbolsEnabled = "False";
                  ChaiziEnabled = "True";
                  ExtBEnabled = "True";
                  CloudPinyinEnabled = "True";
                  CloudPinyinIndex = 1;
                  CloudPinyinBackend = "Baidu";

                  CloudPinyinAnimation = "False";
                  KeepCloudPinyinPlaceHolder = "False";

                  CharsetType = "Simplified";
                  TraditionalChineseFallbackEnabled = "False";
                  IncompletePinyinEnabled = "True";
                  ShowCompletePinyin = "True";
                  AdjustOrderByFrequency = "True";
                  PreferSimplifiedChinese = "True";

                  PreeditMode = "\"Composing pinyin\"";
                  PreeditCursorPositionAtBeginning = "True";
                  PinyinInPreedit = "False";
                  Prediction = "False";
                  PredictionSize = 10;
                  SwitchInputMethodBehavior = "\"Commit current preedit\"";
                  SecondCandidate = "";
                  ThirdCandidate = "";
                  UseKeypadAsSelection = "False";
                  BackSpaceToUnselect = "True";
                  "Number of sentence" = 2;
                  LongWordLengthLimit = 4;
                  VAsQuickphrase = "False";
                  FirstRun = "False";
                  QuickPhraseKey = "";
                };
                sections = {
                  ForgetWord."0" = "Control+7";
                  PrevPage = {
                    "0" = "minus";
                    "1" = "Up";
                    "2" = "KP_Up";
                    "3" = "Page_Up";
                  };
                  NextPage = {
                    "0" = "equal";
                    "1" = "Down";
                    "2" = "KP_Down";
                    "3" = "Next";
                  };
                  PrevCandidate."0" = "Shift+Tab";
                  NextCandidate."0" = "Tab";
                  ChooseCharFromPhrase = {
                    "0" = "bracketleft";
                    "1" = "bracketright";
                  };
                  FilterByStroke."0" = "grave";
                  "QuickPhrase trigger" = {
                    "0" = "www.";
                    "1" = "ftp.";
                    "2" = "http:";
                    "3" = "mail.";
                    "4" = "bbs.";
                    "5" = "forum.";
                    "6" = "https:";
                    "7" = "ftp:";
                    "8" = "telnet:";
                    "9" = "mailto:";
                  };
                };
              };
            };
          };
        };
      };

      environment.sessionVariables = {
        # Wayland 下 GTK/Qt 走 text-input 协议直连 fcitx5 的 wayland frontend，
        # 不要再设 GTK_IM_MODULE / QT_IM_MODULE：那会把应用拽回「客户端输入面板」通路，
        # GNOME 的合成器不让输入法自己弹窗，GTK3 挪候选窗只能先隐藏再显示，候选窗会一直闪
        # （fcitx 上游 FAQ 的已知限制；WowType/水杉的 Linux 文档也都要求 GNOME Wayland 下不设）。
        # XMODIFIERS 留给 X11 / XWayland 应用，SDL_IM_MODULE 留给游戏这类自己接 IM 的程序。
        XMODIFIERS = "@im=fcitx";
        SDL_IM_MODULE = "fcitx";
      };
    })
  ];
}
