{
  pkgs,
  lib,
  pkgsFacts,
  homeKeysView,
}:
let
  facts = pkgsFacts { inherit pkgs; };
  g = facts.packages;
  real = homeKeysView {
    inherit (facts) homeKeys;
    packages = g;
  };

  trySuccess = value: (builtins.tryEval value).success;
  valid = homeKeys: packages: homeKeysView { inherit homeKeys packages; };
  samplePackages = {
    lang = {
      ts = [ pkgs.hello ];
    };
    os = { };
  };
  pathStrings = paths: map (path: lib.concatStringsSep "." path) paths;
in
{
  testHomeKeysRealTableValidates = {
    expr = (builtins.tryEval real.paths).success && real.paths != [ ];
    expected = true;
  };

  testHomeKeysRealPaths = {
    expr = lib.sort builtins.lessThan (pathStrings real.paths);
    expected = lib.sort builtins.lessThan [
      "AI.claude"
      "AI.codex"
      "AI.pi"
      "AI.archon"
      "AI.dagu"
      "AI.deja"
      "AI.mcp"
      "AI.ocr"
      "AI.skills"
      "langs.pnpm"
      "os.helix"
      "os.herdr-app"
      "os.herdr-core"
      "os.nvim"
      "os.yazi"
      "os.cntr"
      "os.gpg"
      "os.lazydocker"
      "os.nh"
      "os.stray-bins"
      "os.nixos.nix-unit"
      "os.ssh-hosts"
      "os.ssh-hosts.github"
      "os.linux-pkgs"
      "works.crawler"
      "desktop.chromium"
      "desktop.firefox"
      "desktop.ghostty"
      "desktop.gnome"
      "desktop.stylix"
      "desktop.vicinae"
      "desktop.zed"
      "desktop.media.mpv"
      "hm.nezha"
      "darwin.baseline"
      "xdg"
      "zzz"
    ];
  };

  testHomeKeysRootAndGroup = {
    expr =
      (valid {
        root = [ "xdg" ];
        groups = {
          AI = {
            misc = [ "dagu" ];
          };
        };
      } samplePackages).paths;
    expected = [
      [ "xdg" ]
      [
        "AI"
        "dagu"
      ]
    ];
  };

  testHomeKeysParentAndChildKey = {
    expr =
      (valid {
        root = [ ];
        groups = {
          os = {
            ssh = [
              "ssh-hosts"
              "ssh-hosts.github"
            ];
          };
        };
      } samplePackages).paths;
    expected = [
      [
        "os"
        "ssh-hosts"
      ]
      [
        "os"
        "ssh-hosts"
        "github"
      ]
    ];
  };

  testHomeKeysRejectsNonAttrset = {
    expr = trySuccess (valid [ ] samplePackages);
    expected = false;
  };

  testHomeKeysRejectsUnknownTopKey = {
    expr = trySuccess (
      valid {
        groups = { };
        bogus = [ ];
      } samplePackages
    );
    expected = false;
  };

  testHomeKeysRejectsMissingGroups = {
    expr = trySuccess (valid { root = [ "xdg" ]; } samplePackages);
    expected = false;
  };

  testHomeKeysRejectsListGroup = {
    expr = trySuccess (
      valid {
        groups = {
          xdg = [ "xdg" ];
        };
      } samplePackages
    );
    expected = false;
  };

  testHomeKeysRejectsNonStringKey = {
    expr = trySuccess (
      valid {
        groups = {
          AI = {
            misc = [ 1 ];
          };
        };
      } samplePackages
    );
    expected = false;
  };

  testHomeKeysRejectsEmptySegment = {
    expr = trySuccess (
      valid {
        groups = {
          AI = {
            misc = [ "dagu..server" ];
          };
        };
      } samplePackages
    );
    expected = false;
  };

  testHomeKeysRejectsDuplicateAcrossDrawers = {
    expr = trySuccess (
      valid {
        groups = {
          AI = {
            a = [ "dagu" ];
            b = [ "dagu" ];
          };
        };
      } samplePackages
    );
    expected = false;
  };

  testHomeKeysRejectsDuplicateRoot = {
    expr = trySuccess (
      valid {
        root = [
          "xdg"
          "xdg"
        ];
        groups = { };
      } samplePackages
    );
    expected = false;
  };

  testHomeKeysRejectsPackageLeaf = {
    expr = trySuccess (
      valid {
        groups = {
          lang = {
            tools = [ "ts" ];
          };
        };
      } samplePackages
    );
    expected = false;
  };

  testHomeKeysRejectsPackageAncestor = {
    expr = trySuccess (
      valid {
        root = [ "lang" ];
        groups = { };
      } samplePackages
    );
    expected = false;
  };

  testHomeKeysRejectsPackageDescendant = {
    expr = trySuccess (
      valid {
        groups = {
          lang = {
            tools = [ "ts.extra" ];
          };
        };
      } samplePackages
    );
    expected = false;
  };
}
