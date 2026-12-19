---
description: Rules for modules
applyTo: "modules/**"
---

# modules

## rules

### must

- `modules/nixos/{os,hardware,desktop,infra}` 中的能力型模块只定义 options 和实现本身，不要在角色包装中加 `enable = true`。
- 角色是否启用某能力，直接在 `hosts/<family>/<machine>/_<class>/default.nix` 中声明；自定义参数也直接在 host 层处理。
- 遇到容易与上游 NixOS 选项混淆的模块名时，命名要体现语义边界（如区分 systemd watchdog 与 `services.watchdogd`）。
