{ lib }:
{ homeKeys, packages }:
let
  pathStr = path: lib.concatStringsSep "." path;

  fail = msg: throw "homeKeys: ${msg}";

  ensureAttrs =
    where: value: if builtins.isAttrs value then value else fail "${where} must be an attrset";

  splitKey =
    where: key:
    if !(builtins.isString key) then
      fail "${where}: key must be a string, got ${builtins.typeOf key}"
    else
      let
        segments = lib.splitString "." key;
      in
      if key == "" || builtins.any (segment: segment == "") segments then
        fail "${where}: invalid key '${key}' (empty path segment)"
      else
        segments;

  ensureList =
    where: value:
    if builtins.isList value then value else fail "${where} must be a list of key strings";

  table = ensureAttrs "homeKeys" homeKeys;
  allowedTop = [
    "groups"
    "root"
  ];
  unknownTop = lib.filter (name: !(builtins.elem name allowedTop)) (builtins.attrNames table);
  groups = if table ? groups then ensureAttrs "homeKeys.groups" table.groups else [ ];
  root = if table ? root then ensureList "homeKeys.root" table.root else [ ];

  entries =
    if unknownTop != [ ] then
      fail "unknown top-level keys: ${lib.concatStringsSep ", " unknownTop}"
    else if groups == [ ] && !(table ? groups) then
      fail "missing 'groups' attrset"
    else
      map (key: {
        origin = "homeKeys.root";
        path = splitKey "homeKeys.root" key;
      }) root
      ++ lib.concatMap (
        group:
        let
          drawers = ensureAttrs "homeKeys.groups.${group}" groups.${group};
        in
        lib.concatMap (
          drawer:
          let
            where = "homeKeys.groups.${group}.${drawer}";
            items = ensureList where drawers.${drawer};
          in
          map (key: {
            origin = where;
            path = [ group ] ++ splitKey where key;
          }) items
        ) (builtins.attrNames drawers)
      ) (builtins.attrNames groups);

  keyStrings = map (entry: pathStr entry.path) entries;
  duplicates = lib.unique (
    lib.filter (name: builtins.length (lib.filter (other: other == name) keyStrings) > 1) keyStrings
  );

  collectLeaves =
    prefix: value:
    if builtins.isList value then
      [ prefix ]
    else if builtins.isAttrs value then
      lib.concatLists (lib.mapAttrsToList (name: child: collectLeaves (prefix ++ [ name ]) child) value)
    else
      fail "packages: leaf at ${pathStr prefix} is not a list";

  packageLeaves = collectLeaves [ ] packages;

  pathExists =
    node: path:
    if path == [ ] then
      true
    else if builtins.isAttrs node && node ? ${builtins.head path} then
      pathExists node.${builtins.head path} (builtins.tail path)
    else
      false;

  isPrefix = prefix: path: lib.take (builtins.length prefix) path == prefix;

  packageConflicts = lib.concatMap (
    entry:
    let
      inherit (entry) path;
      touchesLeaf = builtins.any (leaf: isPrefix path leaf || isPrefix leaf path) packageLeaves;
    in
    lib.optionals (pathExists packages path || touchesLeaf) [ "${pathStr path} (from ${entry.origin})" ]
  ) entries;

  paths = map (entry: entry.path) entries;
in
if duplicates != [ ] then
  fail "duplicate key paths: ${lib.concatStringsSep ", " duplicates}"
else if packageConflicts != [ ] then
  fail "key path collides with packages tree: ${lib.concatStringsSep ", " packageConflicts}"
else
  {
    inherit paths;
    tree = lib.foldl' (acc: path: lib.recursiveUpdate acc (lib.setAttrByPath path { })) { } paths;
  }
