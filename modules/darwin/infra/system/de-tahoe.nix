_: {
  system.defaults.CustomUserPreferences."NSGlobalDomain" = {
    # macOS 27 Appearance → Liquid Glass 滑块（0..1）。
    # 0 = 最清（模糊 sigma 最小）；默认 0.5；1 = 最霜化（模糊 sigma 最大）。
    # 为省电取 0，而不是社区里常见的 1（Tinted 反而更模糊）。
    NSGlassTintAmount = 0.0;
  };
}
