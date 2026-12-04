# 2026-12-04 独立验收复查

目的：针对两次验收反馈，复查公开包在 MoonBit RC1 的完整原生构建与 SQLite 数据同步，完成必要的验证流程加固。本轮没有复现新的业务缺陷；0.3.11 保留 0.3.10 已完成的兼容修复、依赖及业务逻辑。

## 已发布 0.3.10 的重新验证

检查当日官方元数据与本地 `moon version --all` 一致：`moonc v1.0.0-rc1+3c0520448 (2026-11-26)`、`moon` / `moonrun 0.1.20261126 (ccd306a)`。依赖树确认 `moonbit-community/sqlite3@0.2.5`、`moonbitlang/async@0.22.7`、`moonbitlang/x@0.5.7`。GitHub main 当时为 `e26ad2974e5a03f015b1faca5f351bd10e3c8104`。

重新下载公开 ZIP 0.3.10，SHA256 与服务端一致：`4b09d4dc5d34fd050c9c57d3748c5d6f756a064d9efebc4aa5427d6906dbf6bc`。在无项目级 `_build`、`.mooncakes` 的新目录解包并按 README 重新执行完整 `scripts/verify.py`，再执行 release 构建、版本检查、release integration/REAL 及 demo，全部退出 0。共享 SDK、全局 registry/cache，不把这个结果描述为全新机器；原版本的三套冷 CI 另有实际记录。

## 新增长期检查

- `sqlite/acceptance_matrix_test.mbt`：复合 WITHOUT ROWID 主键、整数向 REAL 的同数值主键转换、同拼写但不同存储类的键、BOM/NUL/Unicode、极端 Int64/REAL；JSON/JSONL 往返，普通、压缩、筛选三个消费者，部分应用后的确认修复、清理及后续同步。原 0.3.10 的独立公开 API 消费已通过这组组合。
- `scripts/verify_archive.mbtx`：在构建目录创建新打包目录，使用 `moon package`，解包到空目录，确认包含原生适配器、CLI、验证脚本和一致的模块清单；重新解析依赖，执行严格 native check/build，运行刚构建的 CLI 版本及真实 SQLite integration。仅共享 SDK 与全局注册表/缓存，不复制项目生成物。
- CI 在既有完整验证后检查生成接口有无漂移，并执行上述归档验证。固定 RC1 的 Windows/Linux 和官方 latest Linux 都执行这些门槛。

本地 0.3.11 已通过完整 `scripts/verify.py`（native 91/91、JS 20/20、wasm-gc 20/20，九项独立集成回归均通过），生产代码仍为 5,068 有效行，生成公开接口无差异。新增实际归档门槛也通过：解包后正常解析 SQLite 0.2.5，native 严格检查、构建、CLI 版本 `MoonCDC 0.3.11` 和集成均成功。已发布 0.3.10 的 debug/release REAL 回归各完成 5,134 个有限值的逐位比较。上述属于本机验证，远程及新发布状态以相应服务回执为准。

在项目根运行：

```text
moon version --all
moon update
python scripts/verify.py
moon run scripts/verify_archive.mbtx --target native --deny-warn
```

归档验证使用 Python 标准库解包和现有独立 SQLite 集成脚本，不修改原有用户数据库。正式验收仍应使用实际发布版本及对应提交，通过新 CI 与公开包验证确认，不以历史版本通过代替当前结果。
