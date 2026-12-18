---
description: Rules for hosts
applyTo: "hosts/**"
---

# hosts

## what

### 目录约定

- `hosts/<family>/<machine>/`：每台机器的 identity，包含 `meta.nix`、den class 目录 `_nixos/`（或 `_darwin/`、`_systemManager/`）与 HM 目录 `_homeManager/`；OS 模块放 class 目录，HM 内容放 `_homeManager/`；节点由 `lib/fleet` 扫描 `meta.nix` 自动派生，无需手动注册 flake outputs
- `hosts/_base/<name>/`：类型层/家族层共享配置（system `default.nix` + `home.nix` + 默认 `disko.nix`/`hardware.nix`）

### 静态事实（hosts fleet）

- `task nix:hosts:json`
- `task nix:hosts:md`：同一份数据的人可读摘要。
- `task nix:hosts:show NODE=<host>`：单节点。
- `task nix:hosts:peers`：声明节点 vs tailscale 实际 peer；按 tailnet 设备名比较
  （`tailscale.hostname`，缺省等于节点名），`globals.tailnet.knownDevices`
  里的手机等设备不算 undeclared。

### 配置层事实（求值后）

- `nix eval --impure --json .#fleetFacts.<host>`：实际 enabled systemd units +
  firewall。只读、惰性；darwin/sm 无对应 option 时为 null。

### 约定

- `comments.notes` 非权威，仅作备注。
- `comments.online` 是人工快照，不是实时探针。
- `comments.lifecycle`：`active` / `staging` / `retired`；`retired` 不参与部署。
- `comments.hosting.form`：`physical` / `vm` / `pa`，与 `tailscale.role`
  （网络加入能力）正交；VPS/WSL 都归 `vm`，厂商托管归 `pa`。
- `comments.billing` 仅付费机；`hosting.provider` 是购买/托管渠道。
- `tailscale.hostname` 是 tailnet 设备名（MagicDNS label），不是 OS hostname。

## rules

### must

- 未知事实必须显式上报给人，不要猜。

### must not

- agent 不得依据 `comments.notes` 做决策。
