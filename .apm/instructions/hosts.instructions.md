---
description: Rules for hosts
applyTo: "hosts/**"
---

# hosts

## what

### 目录约定

- `hosts/<family>/<machine>/`：每台机器的 identity，包含 `meta.nix`、den class 目录 `_nixos/`（或 `_darwin/`、`_systemManager/`）与 HM 目录 `_homeManager/`；OS 模块放 class 目录，HM 内容放 `_homeManager/`；节点由 `lib/fleet` 扫描 `meta.nix` 自动派生，无需手动注册 flake outputs
- `hosts/<family>/_base/`：该 family 独占的共享配置（system `default.nix` + `home.nix` + 默认 `disko.nix`/`hardware.nix`）
- `hosts/**/meta.nix` 是 host identity 唯一来源；`hosts/<family>/_base/` 不产生节点。
- `den.users/den.hosts/den.homes/den.aspects` 由 `modules/den/{hosts,users,aspects}.nix` 生成；host 的 HM 内容经节点 aspect + `den.batteries.host-aspects` 投影到 primary user。

### 静态事实（hosts fleet）

- `task nix:hosts:json`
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
- `hosts/<family>/_base/` 与该 family 1:1，只能被本 family 的 host import，禁止跨 family 引用。
- `hosts/hm/**` 节点是 `kind = "home"` 的 hm-only 组：只产 `homeConfigurations`，不产 NixOS/systemManager/deploy 节点，由 `ansible-hm` / `task nix:hm:apply` 交付。
- hm PA 三层边界：Platform 管 boot/sshd/apt，Nix 管 home 目标状态，Ansible 管 runtime transition。
- `hosts/hm/_base/ansible` 与 `hosts/sm-vps/_base/ansible` 不可互换。
- hm PA 支持契约仅 Linux + systemd + root + 持久 home + x86_64 + Debian/Ubuntu。
- sm-vps `bootstrap.yml` 只做系统基础（用户/Nix/基础配置/可选 tailscale），不做 HM/sm switch，也不 rsync flake——这些归 deploy-rs。
- WSL host 只做 NixOS system 配置：不挂 HM/home-core，不 import `hosts/nixos-vps`/disko/hardware，不走 deploy-rs。
- WSL repo 放 ext4；首次改默认用户用 `nixos-rebuild boot`，不要 `switch`。
- PA 退役或不再信任时，必须移除其 fleet master age key 并轮换 fleet key。

### must not

- agent 不得依据 `comments.notes` 做决策。
- fleet master age key 不写入 repo。
