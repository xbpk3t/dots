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
- 版本策略：有状态/入口/CI 关键服务保持版本 pin；其余 `latest` 服务交给 watchtower，升级失败用 `task cntr:diff` 定位。
- 本地验证：`CNTR_DIR=home/base/os/docker/cntr CNTR_DRY_RUN=true task cntr:reconcile`；运行态 `task cntr:status`；漂移 `task cntr:diff`（`CNTR_STRICT=true` 可非零退出）。

### must not

- 禁止手改 VPS 上的 `~/.cntr`（只读 symlink）。
- 不用 Nix `oci-containers` 承载 Compose 服务；除非未来重新评估时满足 LUC-515 的 5 项准入测试：连续 6 个月零实质配置变更、单容器或仅 ordering 依赖、镜像已 pin、不使用 compose-only 特性、不触碰 edge/caddy/postgres/watchtower 共享边界。
