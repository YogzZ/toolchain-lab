# 阶段 2：从零构建完整编译器

这个阶段用 Rust 从零构建一套端到端编译器：从极简类 C 前端 `tinyc` 降级到带内存扩展的 [Bril](https://capra.cs.cornell.edu/bril/) IR，在 `bril-opt` 中完成局部优化、数据流分析、支配树与 `mem2reg`、SSA、循环优化与 GVN、别名分析与函数内联，最后通过 RISC-V 后端生成汇编，交由阶段 1 的 `rv-ld` 链接并在 QEMU 中运行。

做完这个阶段，一段含指针、数组、分支、循环和函数调用的高级语言源码，从解析降级到可执行文件运行的每一个环节，都由你自己亲手实现。

## Labs

| Lab | 内容 | 产出 |
| --- | --- | --- |
| [2.1 frontend](lab1-frontend.md) | 微型类 C 前端与 IR 降级 | `tinyc` 前端（输出 Bril `core` + `mem`） |
| [2.2 local](lab2-local.md) | CFG 与局部优化 | CFG、TDCE、带内存意识的 LVN |
| [2.3 dataflow](lab3-dataflow.md) | 数据流分析框架 | 通用 worklist 求解器与三个分析 |
| [2.4 ssa](lab4-ssa.md) | 支配树、`mem2reg` 与 SSA | 支配树、`mem2reg`、`to-ssa`、`from-ssa` |
| [2.5 loop](lab5-loop.md) | 循环优化、GVN 与 UB 语义 | LICM、GVN、Brench 报告 |
| [2.6 mem-ipo](lab6-mem-ipo.md) | 别名分析、内存优化与函数内联 | Basic AA、RLE/DSE、Call Graph 内联 |
| [2.7 isel](lab7-isel.md) | RISC-V 后端一：指令选择与全溢出 | `runtime/`、模式匹配指令选择、端到端测试 |
| [2.8 regalloc](lab8-regalloc.md) | RISC-V 后端二：寄存器分配与随机差分 | 线性扫描分配器、随机程序生成器与缩减器 |

## 环境

```bash
git clone https://github.com/sampsyo/bril.git
cd bril
# 按仓库 README 安装 bril-txt（bril2json / bril2txt）与支持内存扩展的 brili 解释器
pip install turnt   # 快照测试
```

- [Bril 文档](https://capra.cs.cornell.edu/bril/)：语言规范（`core` 与 `mem` 扩展）及工具说明
- [Brench](https://capra.cs.cornell.edu/bril/tools/brench.html)：批量跑基准、统计动态指令数
- [Turnt](https://github.com/cucapra/turnt)：快照测试
- Bril 仓库里的 `bril-rs/` 提供了 Rust 的 Bril 数据结构，可以直接依赖，也可以自己用 `serde` 定义（注意启用 `mem` 扩展指令与指针类型）

代码组织在 `stage2-compiler/` 下：

```text
stage2-compiler/
├── tinyc/      # Lab 2.1 类 C 前端
├── bril-opt/   # Lab 2.2–2.8 优化器与 RISC-V 后端
└── runtime/    # Lab 2.7 运行时（start.S、print.S、alloc.S）
```

## 评测方式

每个优化 pass 都要满足两点：

1. **正确**：`brili` 运行结果与优化前一致
2. **有效**：`brili -p` 统计的动态指令数整体下降或持平

用 Bril 仓库 `benchmarks/core`、`benchmarks/mem` 以及 Lab 2.1 自己写的 `tinyc` 程序作为回归基准。Brench 配置示例（`brench.toml`）：

```toml
extract = 'total_dyn_inst: (\d+)'
benchmarks = '../bril/benchmarks/core/*.bril'

[runs.baseline]
pipeline = ["bril2json", "brili -p {args}"]

[runs.lvn]
pipeline = ["bril2json", "bril-opt --pass tdce,lvn", "brili -p {args}"]
```

`brench brench.toml > results.csv` 会对每个程序运行每个 pipeline，输出不一致的记为 `incorrect`。之后每新增一个 pass（包括针对 `benchmarks/mem` 和 `tinyc` 产物的 pipeline），就在配置里加一组 run。

## 阶段总结

做完 8 个 lab 后写一篇 1500–2000 字左右的总结，放在 `notes/stage2-summary.md`：从源码降级、栈变量提升（`mem2reg`）、中端分析与过程间优化，一直梳理到 RISC-V 指令选择与寄存器分配；画清 `bril-opt` 的架构图、各个 pass 之间的依赖顺序，以及如果重做你会调整哪些设计。
