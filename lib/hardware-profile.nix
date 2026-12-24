_:
let
  profileFor =
    memGiB:
    if memGiB == null then
      {
        mode = "bal";
        limits = "baseline";
      }
    else if memGiB <= 2 then
      {
        mode = "steady";
        limits = "baseline";
      }
    else if memGiB <= 4 then
      {
        mode = "bal";
        limits = "baseline";
      }
    else if memGiB <= 32 then
      {
        mode = "perf";
        limits = "baseline";
      }
    else
      {
        mode = "perf";
        limits = "high";
      };
in
{
  inherit profileFor;
}
