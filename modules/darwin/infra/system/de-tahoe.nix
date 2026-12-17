# de-tahoe：仅保留 Tahoe / Liquid Glass 专属开关。
#
# 以后出现成熟 de-tahoe 工具时，整个文件可直接删除（cutoff）。
# 其余非 Tahoe 专属配置在同级 system/ 目录的 topic 文件：
#   prefs.nix / desktop.nix / apps.nix / privacy.nix，
#   以及上级目录的 ads.nix。
_: {
  system.defaults.CustomUserPreferences."NSGlobalDomain" = {
    # macOS 27 Appearance → Liquid Glass 滑块（0..1）。
    # 0 = 最清（模糊 sigma 最小）；默认 0.5；1 = 最霜化（模糊 sigma 最大）。
    # 为省电取 0，而不是社区里常见的 1（Tinted 反而更模糊）。
    NSGlassTintAmount = 0.0;
  };
}
