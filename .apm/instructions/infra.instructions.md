---
description: Rules for OpenTofu / terranix infra stacks
applyTo: "infra/**"
---

# infra

## what

使用 terranix 而非 terramate：terranix 保证 Terraform 可以直接从 Nix 取值，让 Nix 的各种 metadata 作为 SSOT。

## rules

### must

- `infra/facts.nix` 是 SSOT；terranix stack 直接 import，不存在中间 facts JSON。
- backend/provider/版本骨架复用 `infra/terranix-lib.nix`，不在 stack 里重复写。
- inventory 只写 `infra/.inventory/`（被 `.gitignore` 忽略），处理完删除；旧文档里的 `infra/inventory` 以本规则为准。
- 预览 / 应用 / 校验：`task tf:plan` / `task tf:apply` / `task tf:validate`；本地全量检查 `task tf:check`。

### must not

- 不手改各 stack 的 `generated.tf.json`：由同目录 `terranix.nix` 生成，改完跑 `task tf:terranix`。
