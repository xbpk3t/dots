{
  mylib,
  ...
}:
{
  # 这里需要注意 mkOutOfStoreSymlink 后面如果配置为相对路径，会被hm认为是nix的一部分，会被作为 /nix/store 软链接到相应的HOME目录下。如果配置为绝对路径，会被指向到 nix store之外的可变目录
  #
  # 源目录在 home/darwin/.hammerspoon/（与 darwin 模块放在一起，不再是仓库根）。
  # import-tree 只收集 .nix 文件，这里的 Lua 资产不会被当成模块，无需空 shim。
  home.file.".hammerspoon" = {
    source = mylib.relativeToRoot "home/darwin/.hammerspoon";
    recursive = true;
    force = true;
  };
}
