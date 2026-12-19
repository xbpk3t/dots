---
role: atom
desc: 给 dots 打包 nixpkgs 未收录的包；flowchart SSOT 定 builder，nvfetcher 管 source
---

## task

### is

把 nixpkgs 未收录的包加进 `pkgs/`，或升级已有本地包。

- builder 选型读 flowchart：`https://cdn.lucc.dev/gh/os/nixos/nixpkgs-pack/nixpkgs-pack.flowchart.puml`
- version / src / hash 走 `nvfetcher.toml` → `pkgs/_sources/generated.nix`（`task nix:nvf`）
- 不手改 generated，不跑 `nix flake check`

## output

**交付：** 包路径、builder 选型依据和验证结果。

### template

```markdown
<包名> → pkgs/<name>/default.nix
builder: <flowchart 分支>
source: nvfetcher <entry> | 手维护（原因）
验证: <eval / build 结果>
```
