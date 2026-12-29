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
3. **follows 默认要写**：先看上游 flake 声明的 nixpkgs 分支，follow 到对应的那个 nixpkgs。例外：上游没有 nixpkgs 输入（den / import-tree / nix-homebrew）、或 follow 会破坏缓存/预编译二进制（llm-agents、nix-unit）时不写，并在条目旁写一行原因。
4. **新增 input 前先证明有用**：`grep -rn 'inputs.<name>'` 找到真实消费点；没有消费点的不加。同时确认上游是否为 flake（`flake = false` 只用于非 flake 源）。
5. **删除 input 后**：跑 `nix flake lock`，确认 lock 无残留节点，再全仓 grep 确认无引用。
6. **第三方 skills 不进 flake**：走 APM（见 `.apm/instructions/skills.instructions.md`）；不要再加 `flake = false` 的 skill source。
7. **不主动 pin 版本**：`flake.lock` 已钉 rev；除非用户要求，不要在 `flake.nix` 写死 tag/版本号。

### hosts

- 查看 `.apm/instructions/hosts.instructions.md`

### lib

- 查看 `.apm/instructions/lib.instructions.md`

### modules

- 查看 `.apm/instructions/modules.instructions.md`

### home

- 跨平台配置放 `home/base/`，平台特有放 `home/darwin/` 或 `home/nixos/`；macOS 用 nix-darwin，NixOS 用 nixosSystem，非 NixOS Debian 用 system-manager（sm 轨）；同一份 HM 配置在不同平台可用包集合可能不同。
- `home/**` 模块只声明参数 option，不得再声明 `options.modules.*.enable`；home 开关统一由 `lib/meta/facts/pkgs.nix` 的 `homeKeys` 登记、`home/pkgs.nix` 合并生成，模块读 `config.modules.<path>.enable`。
- host 的根组 `enable` 会级联同组包 slice 与 home key；只需要子集时显式写子 key 或 `.enable = false` opt-out，不依赖隐式默认（新增 key 默认随根开关生效）。

### secrets

- `secrets/` 是 sops-nix 加密文件（age key），不要解密后明文提交；检查 diff 确认只有密文变更。
- 编辑 / 查看：`task nix:sk:edit` / `task nix:sk:view`；`.sops.yaml` 定义按路径正则的加密规则。

### 通用规则

- 禁止在任何 folder 下添加 `README.md`。如需添加该组件相关内容，且是rules相关，询问用户是否要添加到 `.apm/instructions` 相应文件里。
- 严禁随意修改 `.apm/instructions` 里的内容，如需修改，必须询问用户，并在询问时特别标明。
- git 必须使用 worktree，禁止用 branch
- 修改 Nix 文件后，交付前需跑 `task -g pc`（全量 prek hooks）并 pass 再交付。


### must not

- 以降低代码量/复杂度为第一优先级（正确性、安全等硬约束除外）。任何方案（无论来自用户还是 AI）若显著增加代码量、维护成本或心智负担，AI 必须 debate 并 critic 该方案、说明净增成本与更简替代，不得直接实施。


### VPS 部署

- NixOS VPS（dev/agt/rn2）走 `main` → `deploy` → Hydra/niks3 → comin pull；不要改回手动 push，sm/hm/darwin 不走该链路。
- `require-sigs = true` 不能关闭；签名私钥只在 dev niks3（sops），不下发开发机；手动补推必须经 niks3（服务端签名），`--no-check-sigs` 仅明确紧急时一次性用。
- comin 暂停用 `comin suspend`，不要 `systemctl stop comin`；健康检查排障用 `--check`（直接跑会执行回滚）；comin 只 switch 不 boot，内核/initrd 变更需人工重启。

## workflow

### 测试

```bash
task nix:test                # 当前 host
task nix:test:hm HOST=<node> # hm-only
task nix:test:sm HOST=<node> # sm
```

- 禁止全量执行 `nix flake check` / `task nix:test:full`（仅评估用 `task nix:test`；full 只给 CI 或 ≥16G 机器，本机 4G 会 OOM）。
- 修改 Nix 配置后，交付前需跑 `task nix:test`；单包 eval/build 不算验证。
- 改 `flake.nix` / 共享 den 接线后，覆盖受影响各轨（如 `EVAL_HOST=<host> task nix:test`，跨 OS 加 `EVAL_CONFIG_TYPE=darwinConfigurations`；hm/sm 用上面对应命令）。
- 禁止操作：`nix search`、直接 `nix eval`/`nix build` `nixpkgs#...`、`nix flake show`、全量或循环 eval；单独 eval 仅限单次 `nix eval --impure .#nixosConfigurations.<host>.config.system.build.toplevel.drvPath`。
- nix-unit 单测与被测源码同目录（`lib/**/*-test.nix`）；`tests/` 只放跨层契约测试。
