{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.modules.desktop.fcitx5;
in
{
  options.modules.desktop.fcitx5 = {
    enable = lib.mkEnableOption "fcitx5 input method framework (Wayland frontend + declarative profile)";
  };

  config = lib.mkIf cfg.enable {
    i18n.inputMethod = {
      enable = true;
      type = "fcitx5";

      fcitx5 = {
        waylandFrontend = true;

        addons = [
          # fcitx5-chinese-addons 提供 pinyin 引擎和下面的 punctuation（中文标点）、quickphrase 等 addon。
          pkgs.qt6Packages.fcitx5-chinese-addons
          pkgs.fcitx5-pinyin-zhwiki
        ];

        settings = {
          inputMethod = {
            GroupOrder = {
              "0" = "Default";
            };
            "Groups/0" = {
              Name = "Default";
              "Default Layout" = "us";
              DefaultIM = "pinyin";
            };
            "Groups/0/Items/0" = {
              Name = "keyboard-us";
              Layout = "";
            };
            "Groups/0/Items/1" = {
              Name = "pinyin";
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

            # 这一段是 fcitx5 自带 pinyin 的设置（双拼自然码、云拼音、页大小等）。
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
      # （fcitx 上游 FAQ 的已知限制）。
      # XMODIFIERS 留给 X11 / XWayland 应用，SDL_IM_MODULE 留给游戏这类自己接 IM 的程序。
      XMODIFIERS = "@im=fcitx";
      SDL_IM_MODULE = "fcitx";
    };
  };
}
