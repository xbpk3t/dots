{
  mylib,
  ...
}:
{
  home.file.".hammerspoon" = {
    source = mylib.relativeToRoot "home/darwin/hs";
    recursive = true;
    force = true;
  };
}
