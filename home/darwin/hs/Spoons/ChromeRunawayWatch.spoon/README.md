---
title: ChromeRunawayWatch
date: 2026-12-18
---

## 是什么

监控 macOS 上 Google Chrome 的 renderer 进程 CPU；某个 renderer 连续多次超过
单核 CPU 阈值时 `kill -9` 掉该进程并弹出 compact alert。用于应对页面加载失败后
重试/重渲染死循环，导致 renderer 长期占满单核、耗电飙升的情况。

## 检测与判定

- 每 `checkInterval` 秒执行一次 `LC_ALL=C ps -axo pid=,pcpu=,command=`，在 Lua 内解析。
- 只匹配同时满足以下条件的进程：
  - 命令行带完整 `--type=renderer`；
  - 可执行路径位于 `Google Chrome.app/Contents/` 内（不写死 Helper 版本代号，如 Aperitif）。
- Chrome 主进程、`--type=gpu-process` / `--type=utility` / `--type=network`、
  其他 Chromium/Electron 应用都不会匹配。
- 按 PID 单独计数：`pcpu` 严格大于 `cpuThreshold` 记一次；某次低于阈值或进程消失则清零。
- 连续 `sustainedChecks` 次满足即触发 `kill -9 <pid>`，清掉该 PID 状态、写日志并弹一次 alert。
- 同一 PID 杀掉后状态即删，不会重复弹通知。

## 配置

| 属性 | 默认 | 说明 |
|------|------|------|
| `enabled` | `true` | 是否启用 |
| `cpuThreshold` | `90` | 单核 CPU 百分比阈值（ps pcpu，严格大于才计数） |
| `sustainedChecks` | `3` | 连续超过阈值的检查次数 |
| `checkInterval` | `10` | 检查间隔（秒） |

## API

- `:start()` / `:stop()`：启动/停止自有 timer（重复 `start()` 会先停旧 timer）
- `:status()`：返回当前状态字符串
- `:checkNow()`：立即检查一次

## 设计取舍

- 独立 Spoon + 自有 timer，不并入 `init.lua` 的 limit 共享 coordinator（默认间隔 10s 与 30s 不同）。
- 通知用 `shared_alerts` compact alert（5s），不额外引入菜单栏/热键/GUI。
- 纯函数 `_parsePs` / `_isChromeRenderer` / `_evaluate` 暴露在 Spoon 上，便于用 `hs -c` 喂 fixture 验证。

## 已知局限

- 按进程而非 tab：同一站点多个标签共享 renderer 时会一起变成 “Aw, Snap”。
- 只覆盖 `Google Chrome.app`；Chrome Beta/Canary/Chromium/Electron 不匹配。
- 合法的高负载页面（WASM、视频、重 JS）持续超过阈值也会被 kill；需要时可调高 `cpuThreshold` / `sustainedChecks`。
- macOS `ps` 的 `pcpu` 是近期 CPU 占比的平滑值，不是瞬时采样；多线程 renderer 可超过 100%。
