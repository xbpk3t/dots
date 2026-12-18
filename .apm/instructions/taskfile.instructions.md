---
description: Rules for the global Taskfile and its Nushell helpers
applyTo: "taskfile/**"
---

# taskfile


## what

- `taskfile` 经 `home.file` 链接到 `~/taskfile`，用户通过 `task -g <task>` 调用；task 名、alias、输出格式是跨机稳定接口。
- 调试/验证用 `task -t taskfile/Taskfile.yml <task>` 执行。


## rules


### must

- 修改 taskfile 内容后，必须开 sub-agent 去跑 skill `/taskfile-optimize`来保证 taskfile 始终符合最佳实践。
- 修改 nushell 内容后，必须开 sub-agent 去跑 skill `/zzz nushell` 来保证 nushell 符合最佳实践。
- 必须保证所有可复用 nushell 都在 `taskfile/.nu`，以保证可维护性。


### must not
