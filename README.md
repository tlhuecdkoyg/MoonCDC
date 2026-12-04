# MoonCDC

[![CI](https://github.com/tlhuecdkoyg/MoonCDC/actions/workflows/ci.yml/badge.svg)](https://github.com/tlhuecdkoyg/MoonCDC/actions/workflows/ci.yml)

**MoonBit Change Data Capture：SQLite 持久化变更捕获与可恢复增量投影。**

MoonCDC 为已有 SQLite 表安装事务内的行级触发器，记录带类型的增、删、改事件，提供一致性快照、消费者游标、JSON/JSONL 传输及目标库恢复。项目包含可复用 MoonBit 库和原生命令行工具。SQLite 引擎通过社区绑定复用，不计入本项目代码量。

**0.2.0（2026-11-06）修复 REAL 保真问题。** 0.1.0 的 SQLite 十进制格式化会使部分数值（包括 `1e300`）发生舍入偏移，导致数值变化，或使快照后的正常更新触发 before-image 冲突。新版本以整数有效位和二进制指数精确传输 REAL，恢复前仍严格比较变更前镜像。已有 0.1.0 捕获与目标须按[升级步骤](docs/OPERATIONS.md#upgrading-from-010-to-020)重新初始化；升级不能恢复旧日志中已经丢失的精度。

**当前维护版本为 0.3.11（2026-12-04）。** 延续 0.3.10 的 RC1 兼容性修复，将归档冷构建和复合主键、多消费者组合验证纳入持续集成。针对原生构建故障，0.3.10 已将 SQLite 绑定从 `0.2.4` 升至 `0.2.5`，移除旧绑定对只读 `core/lexbuf.StringScanner` 的直接构造，同时移除 CLI 冗余导入，保留严格警告检查。两版均保留同步状态机、公开业务 API、捕获及传输格式。复验见 [REVIEW-20261204.md](docs/REVIEW-20261204.md) 和[独立验收复查](docs/ACCEPTANCE-RECHECK.md)。0.3.9 的 11 月验证仅代表当时工具链。

**升级要求：** 完整的 0.2.0/0.3.0/0.3.1 捕获须在维护窗口运行 `upgrade-capture`；符合当前结构要求的 0.3.2–0.3.7 捕获沿用现有触发器。更新时替换全部同步及日志清理进程，按[使用手册](docs/OPERATIONS.md)检查源结构和目标一致性。

## 适用场景

- **业务库 → 报表库**：首次快照初始化，随后仅应用变更。同步中断后根据目标库持久化游标恢复，并补齐遗漏的源端确认。
- **本地数据 → 下游索引或缓存**：导出包含 before/after 镜像的 JSONL，下游持久化处理结果后再确认。删除及主键变化显式可见；外部副作用仍需下游自行保证幂等。
- **按条件建立数据子集**：保留完整主键，选择和重命名列，按类型筛选行。进入筛选范围产生插入，离开产生删除；全部被过滤的批次仍推进游标。
- **同步任务运行检查**：查看消费者积压、预演应用、比较同一水位的数据、诊断结构/触发器变化，并按所有消费者的最低游标清理日志。

## 已实现能力

| 组件 | 能力 |
| --- | --- |
| 类型模型 | NULL、Int64、有限 Double、文本、BLOB；REAL 使用整数有效位与二进制指数编码，BLOB 使用十六进制编码 |
| 捕获 | 普通表持久化 AFTER 触发器；事务回滚不留下事件；复合主键及主键更新 |
| 初始化 | 同一事务读取快照、水位并登记消费者 |
| 增量消费 | 源标识隔离、日志连续性检查、批次预算、确认时比较旧游标 |
| SQLite 目标 | 数据与游标同事务提交；重放不重复应用；before-image 冲突时整批回滚 |
| 筛选投影 | 类型严格的过滤器、列选择/重命名、目标持久化规则、防止恢复时偷换规则 |
| 传输 | JSON、带 header/commit 的 JSONL；增量批次解码、截断检测、分批/合批、相邻事件压缩 |
| 运维 | 暂停/恢复、消费者分叉和检查点登记、保留策略预览、分批清理、诊断、审计、安全卸载 |

## 工具链与依赖

0.3.11 的兼容性基线为 **MoonBit `v1.0.0-rc1+3c0520448`（编译器构建日期 2026-11-26）**，对应 `moon` / `moonrun` **`0.1.20261126 (ccd306a)`（构建日期 2026-11-26）**。请通过 `moon version --all` 核对实际版本，不能用旧工具链的测试结果代替 RC1 验证。

- `moonbit-community/sqlite3@0.2.5`（该版本内置 SQLite 3.49.1）
- `moonbitlang/async@0.22.7`、`moonbitlang/x@0.5.7`
- 原生构建需要 C 编译器：Windows 使用 MSVC，Linux 使用 GCC/Clang。
- 测试脚本使用 Python 3.12+；JS 测试需要 Node.js 22+。

安装指定版本时设置官方安装器的 `MOONBIT_INSTALL_VERSION=1.0.0-rc1+3c0520448`，参见 [MoonBit 安装说明](https://www.moonbitlang.com/download/)。纯类型/传输/筛选模块支持 native、JS 和 wasm-gc；SQLite 适配器与 CLI 仅支持 native。CI 在 Windows、Linux 上核对固定 RC1，并另以 Linux 的官方 `latest` 通道检查后续兼容性。

## 快速运行

```sh
moon update
moon build --target native
moon run cmd/main --target native -- help
python examples/demo.py
```

示例创建临时源库和目标库，通过独立 Python SQLite 连接写入，再调用 CLI 同步并审计，不修改已有数据库。

实际数据库示例（`source.db` 必须已存在，`report.db` 必须尚不存在）：

```sh
moon run cmd/main --target native -- plan source.db orders customers
moon run cmd/main --target native -- install source.db orders customers
moon run cmd/main --target native -- bootstrap source.db report.db reporting
moon run cmd/main --target native -- sync source.db report.db reporting
moon run cmd/main --target native -- audit source.db report.db
moon run cmd/main --target native -- status source.db
moon run cmd/main --target native -- retention source.db
moon run cmd/main --target native -- prune-bounded source.db --limit 1000
```

**每个写入源库的连接必须启用 `recursive_triggers=ON` 和 `trusted_schema=ON`。** 前者防止 `REPLACE` 隐式删除漏记，MoonCDC 自身连接自动设置；后者是 SQLite 对触发器内表值 PRAGMA 的执行要求，在验证基线中默认开启。外部应用需确认这两项连接设置。`trusted_schema=OFF` 会使写入以 `unsafe use of virtual table` 失败；需要保持该安全策略的应用不适用当前捕获方式。

完整操作和恢复见 [使用手册](docs/OPERATIONS.md)，协议见 [传输格式](docs/WIRE.md)，一致性边界见 [设计契约](docs/DESIGN.md)。

## 作为库使用

包导入 `tlhuecdkoyg/MoonCDC` 与 `tlhuecdkoyg/MoonCDC/sqlite`。SQLite API 为同步、可抛错 API：

```moonbit
let source = @sqlite.Database::open("source.db")
defer source.close()
let target = @sqlite.Database::open("report.db")
defer target.close()
source.install_capture(["orders"]) |> ignore
target.initialize_projection(source.snapshot("reporting"))
@sqlite.synchronize(source, target, "reporting") |> ignore
```

安装与快照仅在初始化时执行；恢复直接调用 `synchronize`。完整 API 参见各包 `pkg.generated.mbti` 与 SQLite 测试。

`Database::query` 对 `INSERT / UPDATE / DELETE / REPLACE / WITH` 查询提供语句级错误回滚，包括 `RETURNING` 行数超限；已有事务使用内部保存点。`execute` 保留 SQLite 原生语句行为，`OR FAIL` 可能保留成功前缀。显式 `OR ROLLBACK` 仍可终止调用者事务，PRAGMA 设置按 SQLite 规则处理。详见[库接口事务边界](docs/OPERATIONS.md#raw-sql-api-transactions)。

## 正确性边界

- 这是行级变更流与最终一致投影。一个源事务可能跨多个目标批次，不保留任意源事务的边界，不承诺跨系统 exactly-once。
- 安装改变源库结构并增加写入开销。首次快照持有写锁；大规模初始数据需评估锁等待和内存。
- 不支持虚拟表、隐藏/生成列、无显式主键的表、非 BINARY 主键排序规则或自动 DDL 迁移。结构变化需重新初始化。
- 不支持涉及捕获表的外键 `ON UPDATE CASCADE / SET NULL / SET DEFAULT` 动作环，包括经过未捕获表的路径。
- 不支持外键删除动作及后续更新返回同一捕获表并修改主键的路径。两类检查均按结构保守判定，当前行数据不改变结果；普通无环级联、纯删除 `CASCADE` 及无上述路径的非主键自引用 `SET NULL / SET DEFAULT` 可用。
- 目标表不复制源库索引、外键、其他约束和业务触发器，应由同步任务专用；外部修改可能导致后续应用失败。
- 同一目标的筛选规则不可变，修改需要新快照和新目标。独立 `project-*` 传输变换由调用方负责规则一致性。
- 捕获源表不能包含其他业务触发器；同一 main schema 中后加的持久触发器会使验证和后续写入失败。连接私有的 TEMP 业务触发器无法由持久 main 触发器完整检查，调用方必须保证写入连接不安装此类触发器。非 UTF-8 数据库须先按业务流程迁移；非法 UTF-8 TEXT 会使快照、消费或审计明确失败，任意字节应使用 BLOB。
- SQLite 捕获及快照统一将 REAL 的正负零规范化为 `+0.0`，包括源库实际保留负零符号的 BLOB/无类型列。非零有限 REAL 保留 binary64 位模式，独立核心 wire 编解码仍保留负零。审计按该规范化语义比较，不承诺保存源库零的符号位。
- 快照和批次在预算内保存在内存；逐事件读取限制累积量，但单条 SQLite 值仍需解码。wire budget 使用 UTF-16 代码单元，CLI 输入预算使用文件字节。
- 不抵御恶意元数据修改。检测结构漂移和日志缺口不等于恢复已经丢失的事件。
- 快照文件输出、目标初始化与源端登记不构成跨资源事务。失败可能留下消费者登记或空目标文件，按手册处理；不自动删除用户文件。

## 验证与代码统计

```sh
python scripts/verify.py
moon run scripts/verify_archive.mbtx --target native --deny-warn
python scripts/real_regression.py
python scripts/count_loc.py
```

验证包含格式/编译检查、三个后端的适用测试、原生构建，以及 CLI 独立进程与 Python SQLite 集成测试。覆盖外部写入、Int64/NUL 文本/BLOB/实数、持久化恢复、终止未提交写入、重放、筛选、截断输入、保留策略和目标分歧。`scripts/concurrency_regression.py` 另行运行 200 次外部提交、两个共享消费者同步任务与并发日志清理，核查最终全部数据、游标和日志连续性。

`scripts/framing_regression.py` 验证接近默认事件预算的大 BLOB 经 JSONL 导出、导入、确认和重放后逐字节一致。`scripts/crash_recovery_regression.py` 在真实读锁阻塞提交期间终止同步进程，分别检查目标提交前回滚，以及目标已提交、源端尚未确认时的重启恢复；两端最终数据与游标均须一致。这些测试不能替代断电及存储设备故障验证。

独立 REAL 回归脚本在原生构建后可单独运行：`python scripts/real_regression.py`。脚本使用 Python SQLite 写入和读取数据库，以 `struct.pack` 比较源、目标的全部 64 位及存储类型，不复用 MoonCDC 的解码器或相等判断。其 5,134 个有限值覆盖全部有限指数区间、随机有效位、`±1e300`、最大有限数、次正规数和零，并验证 JSON/JSONL 快照、持续更新、删除和重放。核心库测试另行检查负零 wire 往返及非法编码拒绝。

统计只计生产 `.mbt` 非空、非注释行，排除测试、示例、生成接口、依赖、构建产物、帮助文本和 `traits.mbt`。正常代码的括号与声明行计入，SQLite 引擎及 Python 测试不计入 4,000 行要求。

## 原创与许可证

捕获协议、游标恢复、筛选投影、运维接口及 CLI 为本项目实现，非现有 CDC 工具的移植。复用依赖及许可证见 [NOTICE](NOTICE)。本项目采用 [Apache-2.0](LICENSE)。
