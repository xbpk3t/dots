---
description: Rules for custom Nix packages under pkgs/
applyTo: "pkgs/**"
---

# pkgs 打包

## what

- `pkgs/`：自己打包的 nix package；version/src/hash 走 `nvfetcher.toml`（`task nix:nvf`），`pkgs/_sources/` 是生成物不手改

## rules

### must

- 打包/升级先读 `zzz` skill 的 `pack` prompt。
- 新 pkgs 放 `pkgs/<name>/default.nix` 并在 `pkgs/default.nix` 注册，`passthru.absentFromNixpkgs` 必填。
- 单包 eval/build 验证，再 `task nix:test`；禁止 `nix flake check`。
- 必须用 `task nix:pkgs:absent` 判断本地包是否已被 nixpkgs 收编。

### must not

- 禁止手改 `pkgs/_sources/`（由 `nvfetcher.toml` 生成）。
