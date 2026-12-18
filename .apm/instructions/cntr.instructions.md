---
description: Rules for Docker Compose service inventory under home/base/os/docker/cntr
applyTo: "home/base/os/docker/cntr/**"
---

# cntr

## what

- 用来部署一些服务，目前选择使用 `docker compose` 方案。
- 通过 `cntr.nix` 把 `home/base/os/docker/cntr` 分发到目标机器的 `~/.cntr`。

## rules

### must

- 新服务要显式加入 `home/base/os/docker/cntr/watchtower/compose.yml` allowlist 才会自动更新。
- 密钥：明文密钥不入库；sops 渲染到 `~/.config/cntr/env`（`CNTR_ENV_FILE`）。
- compose 统一写 `external: true`（edge 网络由 `cntr.nu` 幂等创建）。
- 部署流程：改 repo → rebuild → `task cntr:reconcile`。
- 本地验证：`CNTR_DIR=home/base/os/docker/cntr CNTR_DRY_RUN=true task cntr:reconcile`；漂移用 `task cntr:diff`（`CNTR_STRICT=true` 可非零退出）。完整服务表见 `home/base/os/docker/cntr/README.md`。

### must not

- 禁止手改 VPS 上的 `~/.cntr`（只读 symlink）。
