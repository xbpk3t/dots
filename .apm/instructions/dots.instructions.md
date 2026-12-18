---
description: Dots project rules
applyTo: "**"
---

# Dots Project Rules

> 本文档只规范 repo 骨架（flake.nix, hosts, lib, modules/home, secrets）；附加能力（pkgs、infra、cntr、taskfile、.github、skills 等）见各自 instruction。
>
> 改动严格保持本 repo 各模块现有 style；以下为无法从代码推断的骨架级硬约束。

## what

骨架 = 改错会影响整仓求值、输出或部署主链的组件：

- `flake.nix` / `flake.lock` + `outputs/default.nix`：输入图与输出组装。
- `hosts/` + `lib/fleet/` + `modules/den/`：host identity、节点发现、den 投影。
- `modules/{nixos,darwin,sm}/`：能力模块（options + 实现）。
- `home/`：home-manager 配置树。
- `lib/`：fleet 视图/部署、meta 事实 SSOT、specialArgs 装配。
- `secrets/` + `.sops.yaml`：sops-nix 密文。

## rules

### flake（inputs 维护）

> `inputs` 是供应链与 lock 漂移的主要面。改动时按以下规则：

1. **声明顺序**：框架（flake-parts / den / import-tree）→ 两个 nixpkgs → OS/HM 层（home-manager / darwin / determinate）→ 能力型 input。顺序无求值语义，只为让 follows 目标出现在上方。
2. **两个 nixpkgs 不合并、不改名**：`nixpkgs`（nixos-unstable）是所有 host 的 pkgs 来源；`nixpkgs-unstable` 只给 Darwin 生态 flake 做 follows。上游分支不同，合并会换树。
3. **follows 默认要写**：先看上游 flake 声明的 nixpkgs 分支，follow 到对应的那个 nixpkgs。例外：上游没有 nixpkgs 输入（den / import-tree / nix-homebrew）、或 follow 会破坏缓存/预编译二进制（rex、llm-agents、nix-unit）时不写，并在条目旁写一行原因。
4. **新增 input 前先证明有用**：`grep -rn 'inputs.<name>'` 找到真实消费点；没有消费点的不加。同时确认上游是否为 flake（`flake = false` 只用于非 flake 源）。
5. **删除 input 后**：跑 `nix flake lock`，确认 lock 无残留节点，再全仓 grep 确认无引用。
6. **第三方 skills 不进 flake**：走 APM 全局 manifest（`home/base/ai/apm.yml` → `~/.apm/apm.yml`，rebuild 后 `apm install -g`）；本地 skills 走 ASN（源在 `home/base/ai/skills/`，不手改生成链接）。不要再加 `flake = false` 的 skill source。
7. **不主动 pin 版本**：`flake.lock` 已钉 rev；除非用户要求，不要在 `flake.nix` 写死 tag/版本号。

### hosts

- `hosts/**/meta.nix` 是 host identity 唯一来源；`lib/fleet/nodes.nix` 自动派生节点，无需手动注册 flake outputs；`hosts/_base/` 不产生节点。
- `den.users/den.hosts/den.homes/den.aspects` 由 `modules/den/{hosts,users,aspects}.nix` 生成；host 的 HM 内容经节点 aspect + `den.batteries.host-aspects` 投影到 primary user。
- 目录布局与 fleet 事实见 `hosts` instruction。

### lib

- `lib/fleet/nodes.nix` 唯一遍历 `hosts/`；`lib/special-args.nix` 收口 pkgs/specialArgs 装配。
- `lib/meta/` 按 `facts/` → `deriv/` → `tests/` 分层；facts 只放声明事实，测试统一 `lib/meta/tests/`（见 `lib/meta/README.md`）。

### modules

- 能力型模块只定义 options 和实现本身，不要在角色包装中加 `enable = true`；启用与参数在 host 层声明；易混名体现语义边界（如 systemd watchdog 与 `services.watchdogd`）。
- 细则见 `modules` instruction。

### home

- 跨平台配置放 `home/base/`，平台特有放 `home/darwin/` 或 `home/nixos/`；macOS 用 nix-darwin，NixOS 用 nixosSystem，非 NixOS Debian 用 system-manager（sm 轨）；同一份 HM 配置在不同平台可用包集合可能不同。

### secrets

- `secrets/` 是 sops-nix 加密文件（age key），不要解密后明文提交；检查 diff 确认只有密文变更。
- 编辑 / 查看：`task nix:sk:edit` / `task nix:sk:view`；`.sops.yaml` 定义按路径正则的加密规则。

### 通用规则

- 禁止全量执行 `nix flake check` / `task nix:test:full` 等命令；日常评估用 `task nix:test`。

### 安全边界

- 未经用户明确确认，不执行部署命令（`nix run .#deploy-rs`、`task nix:hm:apply` 等）。
- 不自动 commit/push，等待用户确认。
- `docs/` 由 docs monorepo 管理，dots 侧只读。
- `AGENTS.md` 是生成物：改 `.apm/instructions/*.instructions.md`，跑 `apm compile`（只读校验 `apm compile --validate`）；不要改 `AGENTS.md`，不要建 `CLAUDE.md`。

## 测试

- 当前 host：`task nix:test`。
- hm-only：`task nix:test:hm HOST=<node>`。
- sm：`task nix:test:sm HOST=<node>`。
- 日常不跑 `nix flake check` / `task nix:test:full`（仅评估用 `task nix:test`；full 只给 CI 或 ≥16G 机器，本机 4G 会 OOM）。
- nix-unit 单测与被测源码同目录（`lib/**/*-test.nix`）；`tests/` 只放跨层契约测试。
