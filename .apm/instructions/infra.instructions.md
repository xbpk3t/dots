---
description: Rules for OpenTofu / terranix infra stacks
applyTo: "infra/**"
---

# infra

## what

`infra/` 是 Terramate 编目的独立 OpenTofu root-module stacks；每个 stack 用 terranix 生成 Terraform JSON，共享事实来自 `infra/facts.nix`（SSOT）。

## rules

### must

- `infra/facts.nix` 是 SSOT；terranix stack 直接 import，不存在中间 facts JSON。
- backend/provider/版本骨架复用 `infra/terranix-lib.nix`，不在 stack 里重复写。
- inventory 只写 `infra/.inventory/`（被 `.gitignore` 忽略），处理完删除；旧文档里的 `infra/inventory` 以本规则为准。
- 预览 / 应用 / 校验：`task tf:plan` / `task tf:apply` / `task tf:validate`；本地全量检查 `task tf:check`。
- stack 目录唯一约定 `infra/stacks/<provider>/<service>/`；每个 stack 独立 root module/state；新增 stack 优先 terranix，默认不引入新 HCL。
- R2 stateKey 保留历史 `homelab/` 前缀，不随目录扁平化而改名（避免迁移 state）。
- 所有 stack 的 `terranix.nix` 是唯一手写源；`generated.tf.json` 按需生成且不入库（被 `.gitignore` 忽略），stack 任务与 `task tf:check` 会自动生成；`terraform fmt` / `tflint` / `terraform-ls` 不适用，用 `tofu validate` / `tofu plan` / `task tf:check` 验证。
- R2 state bucket `luck-dotfiles-opentofu-state` 是 bootstrap resource，不放进任何 stack；改 `hosts/**/meta.nix` 或 `infra/facts.nix` 后重跑 `task tf:terranix`。
- CI：PR 跑只读 `tf-plan`；merge main 默认不自动 apply（仅 `INFRA_AUTO_APPLY=true` 或手动 `workflow_dispatch`）；scheduled drift plan exit 2 表示漂移，先确认再 apply。
- 所有权红线：`music.lucc.dev` 归 Workers stack，`docs/blog.lucc.dev` 归 docs repo；同一 hostname 不得双写。
- Email Routing catch-all 不纳管（MX/SPF/DKIM 在 DNS stack）。
- KV 的 `__me-workers_sites_assets` 不纳管；D1/KV/R2 是 adopt-existing，首次应 `no-op plan`。
- Tailnet ACL 默认拒绝，必须按“先 tag/re-auth 再 deny”的两阶段切换。
- `deviceCapabilityTags` 只列当前 tailnet 设备。
- 退役 tailnet 设备：先从 `deviceCapabilityTags` 删条目会让 `tailscale_device_key.servers` 触发 destroy 并重新启用 key 过期；必须按 `task tf:state-rm STACK=infra/stacks/tailscale/tailnet ADDRESS='tailscale_device_key.servers["<device>"]'` 先摘 state，再删配置（该资源有 `prevent_destroy`，顺序反了 plan 会报错）。
- `tailscale up --force-reauth` 必须带 authkey。
- Tailscale SSH 已关闭（SSH 走 OpenSSH）。

### must not

- 不手改各 stack 的 `generated.tf.json`：由同目录 `terranix.nix` 按需生成、不入库；需要重建跑 `task tf:terranix`（`STACK=...` 可只生成单个）。
