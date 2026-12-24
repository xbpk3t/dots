{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.modules.AI.apm;
in
{
  options.modules.AI.apm.enable = lib.mkEnableOption "APM (agent package manager)";

  # TODO(llm-agents#12494): switch home.packages to
  # `inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.apm-bin`
  # (or whatever name upstream chooses) once
  # https://github.com/numtide/llm-agents.nix/pull/12494 lands, then delete
  # `pkgs/apm-bin` and the four `apm-bin-*` entries in nvfetcher.toml.
  config = lib.mkIf cfg.enable {
    home.packages = [ pkgs.apm-bin ];
  };
}
