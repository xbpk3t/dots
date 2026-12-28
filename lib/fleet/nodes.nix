{
  lib,
  hostsDir ? ../../hosts,
}:
let
  isDir = type: type == "directory";

  topEntries = builtins.readDir hostsDir;

  nameSegment = name: builtins.match "[a-z0-9]+(-[a-z0-9]+)*" name != null;

  kindToClass = {
    nixos = "nixos";
    darwin = "darwin";
    sm = "systemManager";
    home = null;
  };
  knownKinds = builtins.attrNames kindToClass;

  kindError =
    name: kind:
    let
      prefix = if name == null then "fleet: unknown kind" else "fleet: '${name}' has unknown kind";
    in
    "${prefix} '${toString kind}' (expected one of ${lib.concatStringsSep ", " knownKinds})";

  isKnownKind = kind: kindToClass ? ${toString kind};

  hostClassOf =
    kind: if isKnownKind kind then kindToClass.${toString kind} else throw (kindError null kind);

  homeDir = node: node.path + "/_homeManager";
  hasHome = node: builtins.pathExists (homeDir node + "/home.nix");
  sharedHomeFor = user: ../../home + "/${user}/default.nix";

  primaryUser = (import ../meta/facts/globals.nix).identity.user.username;

  hostNodes = lib.filterAttrs (_: node: hostClassOf node.kind != null) allNodes;

  deployDrivers = [
    "deploy-rs"
    "ansible-hm"
  ];

  singboxProtocolDefaults = {
    hy2 = {
      port = 8500;
    };
    vmessWs = {
      port = 9443;
      path = "/vmess";
    };
    tuic = {
      port = 10443;
      congestionControl = "bbr";
    };
    anytls = {
      port = 11443;
      alpn = [
        "h2"
        "http/1.1"
      ];
    };
  };

  normalizeSingbox =
    name: meta:
    if !(meta ? singbox) then
      meta
    else
      let
        sb = meta.singbox;
        declaredDefaults = lib.intersectAttrs sb singboxProtocolDefaults;
        missingDomains = lib.filter (protocol: (lib.attrByPath [ protocol "domain" ] "" sb) == "") (
          builtins.attrNames declaredDefaults
        );
      in
      assert lib.assertMsg (missingDomains == [ ])
        "fleet: '${name}' singbox protocols require non-empty domain: ${lib.concatStringsSep ", " missingDomains}";
      meta
      // {
        singbox =
          sb
          // {
            vlessPort = sb.vlessPort or 8443;
          }
          // lib.mapAttrs (protocol: defaults: defaults // sb.${protocol}) declaredDefaults;
      };

  # 注意：`tailscale status` 的 HostName 是 OS hostname，DNSName 才是设备名；
  # 这里对齐的是后者。
  normalizeTailscale =
    name: meta:
    if !(meta ? tailscale) then
      meta
    else
      meta
      // {
        tailscale = meta.tailscale // {
          hostname = meta.tailscale.hostname or name;
        };
      };

  scanNode =
    name: path:
    let
      meta = import (path + "/meta.nix");
      forbidden = lib.filter (field: meta ? ${field}) [
        "hostName"
        "name"
        "path"
        "deployDriver"
      ];

      deployDriver =
        if meta ? deploy && meta.deploy ? driver then
          meta.deploy.driver
        else if meta.kind == "home" then
          "ansible-hm"
        else if meta ? deploy then
          "deploy-rs"
        else
          null;

      driverKnown = deployDriver == null || builtins.elem deployDriver deployDrivers;

      homeDriverValid = !(meta.kind == "home" && deployDriver == "deploy-rs");

      kindKnown = isKnownKind meta.kind;
      commentsValid = builtins.isAttrs (meta.comments or null);
    in
    assert lib.assertMsg kindKnown (kindError name meta.kind);
    assert lib.assertMsg (forbidden == [ ])
      "fleet: '${name}' meta.nix must not declare ${lib.concatStringsSep ", " forbidden} (derived from the hosts path)";
    assert lib.assertMsg commentsValid "fleet: '${name}' meta.nix must declare comments as an attrset";
    assert lib.assertMsg driverKnown
      "fleet: '${name}' has unknown deploy.driver '${toString deployDriver}' (expected deploy-rs or ansible-hm)";
    assert lib.assertMsg homeDriverValid
      "fleet: '${name}' is kind=home but deploy.driver=deploy-rs; use ansible-hm (default) or omit deploy.driver";
    normalizeTailscale name (normalizeSingbox name meta)
    // {
      inherit name path;
      hostName = name;
      inherit deployDriver;
    };

  scanTop =
    topName:
    let
      topPath = hostsDir + "/${topName}";
      entries = builtins.readDir topPath;
      dirs = lib.filterAttrs (_: isDir) entries;
      children = lib.filterAttrs (
        childName: _:
        !(lib.hasPrefix "_" childName) && builtins.pathExists (topPath + "/${childName}/meta.nix")
      ) dirs;
      strays = lib.filter (childName: !(lib.hasPrefix "_" childName) && !(children ? ${childName})) (
        lib.attrNames dirs
      );
      kinds = lib.unique (
        lib.mapAttrsToList (childName: _: (import (topPath + "/${childName}/meta.nix")).kind) children
      );
      childNodes = lib.mapAttrs' (
        childName: _:
        lib.nameValuePair "${topName}-${childName}" (
          scanNode "${topName}-${childName}" (topPath + "/${childName}")
        )
      ) children;
    in
    assert lib.assertMsg (!(entries ? "meta.nix"))
      "fleet: '${topName}' is a top-level node; nodes must live at hosts/<family>/<machine>/, shared layers at hosts/<family>/_base/";
    assert lib.assertMsg (nameSegment topName)
      "fleet: family '${topName}' must be lowercase [a-z0-9-] (it becomes part of every hostname)";
    assert lib.assertMsg (children != { })
      "fleet: family '${topName}' has no machines; add hosts/${topName}/<machine>/ or delete the directory";
    assert lib.assertMsg (strays == [ ])
      "fleet: hosts/${topName}/ has non-node dirs: ${lib.concatStringsSep ", " strays} (prefix with _ for a non-node dir, or move shared layers to hosts/<family>/_base/)";
    assert lib.assertMsg (lib.all nameSegment (
      lib.attrNames children
    )) "fleet: machine dirs under hosts/${topName}/ must be lowercase [a-z0-9-]";
    assert lib.assertMsg (lib.length kinds == 1)
      "fleet: family '${topName}' mixes kinds (${lib.concatStringsSep ", " kinds}); a family is one kind of machine";
    {
      ${topName} = childNodes;
    };

  groups = lib.foldl' (acc: topName: acc // (scanTop topName)) { } (
    lib.filter (name: isDir topEntries.${name} && !(lib.hasPrefix "_" name)) (lib.attrNames topEntries)
  );

  allNodes = lib.foldl' (
    acc: group:
    let
      duplicates = lib.filter (nodeName: acc ? ${nodeName}) (lib.attrNames group);
    in
    if duplicates != [ ] then
      throw "fleet: duplicate node name(s): ${lib.concatStringsSep ", " duplicates}"
    else
      acc // group
  ) { } (lib.attrValues groups);
in
{
  inherit
    allNodes
    hostNodes
    hostClassOf
    hasHome
    homeDir
    sharedHomeFor
    primaryUser
    deployDrivers
    ;
  nodes = allNodes;
}
