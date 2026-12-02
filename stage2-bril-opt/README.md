# 阶段 2：中端优化与代码生成

上一阶段：[阶段 1](../stage1-riscv-linker/README.md) · [返回课程主页](../README.md) · 下一阶段：[阶段 3](../stage3-gemm-opt/README.md)

这个阶段在 [Bril](https://capra.cs.cornell.edu/bril/) 上用 Rust 写一套中端优化器。Bril 是 Cornell CS 6120 的教学 IR，用 JSON 表示。它的指令集小，配套工具齐全，可以把精力集中在算法上。

这个阶段的产出是命令行工具 `bril-opt`。它从标准输入读取 Bril JSON，按 `--pass` 指定的顺序执行优化，输出优化后的程序。最后一个 lab 给它加上 RISC-V 后端，生成的汇编由阶段 1 写的 `rv-ld` 链接，在 QEMU 中运行。

## Labs

| Lab | 内容 | 产出 |
| --- | --- | --- |
| [2.1 local](lab1-local.md) | CFG 与局部优化 | CFG、TDCE、LVN |
| [2.2 dataflow](lab2-dataflow.md) | 数据流分析框架 | 通用 worklist 求解器与三个分析 |
| [2.3 ssa](lab3-ssa.md) | 支配树与 SSA | `to-ssa`、`from-ssa` |
| [2.4 loop](lab4-loop.md) | 循环优化与全局值编号 | LICM、GVN、Brench 报告 |
| [2.5 codegen](lab5-codegen.md) | RISC-V 后端 | 指令选择、线性扫描寄存器分配、差分测试 |

## 环境

```bash
git clone https://github.com/sampsyo/bril.git
cd bril
# 按仓库 README 安装 bril-txt（bril2json / bril2txt）和 brili 解释器
pip install turnt   # 快照测试工具
```

- [Bril 文档](https://capra.cs.cornell.edu/bril/)：语言规范与工具说明
- [Brench](https://capra.cs.cornell.edu/bril/tools/brench.html)：批量跑基准、统计动态指令数
- [Turnt](https://github.com/cucapra/turnt)：快照测试
- Bril 仓库里的 `bril-rs/` 提供了 Rust 的 Bril 数据结构，可以直接依赖，也可以自己用 `serde` 定义

代码放在 `stage2-bril-opt/bril-opt/`，Lab 2.5 的运行时放在 `stage2-bril-opt/runtime/`。

## 评测方式

每个优化都要满足两点：

1. **正确**：`brili` 运行结果与优化前一致
2. **有效**：`brili -p` 统计的动态指令数不增加

用 Bril 仓库 `benchmarks/` 下的程序做回归测试。Brench 配置示例（`brench.toml`）：

```toml
extract = 'total_dyn_inst: (\d+)'
benchmarks = '../bril/benchmarks/core/*.bril'

[runs.baseline]
pipeline = ["bril2json", "brili -p {args}"]

[runs.lvn]
pipeline = ["bril2json", "bril-opt --pass tdce,lvn", "brili -p {args}"]
```

`brench brench.toml > results.csv` 会对每个程序运行每个 pipeline，输出不一致的记为 `incorrect`。之后每加一个 pass，就在配置里加一个 run。

## 阶段总结

做完 5 个 lab 后写一篇 1500 字左右的总结，放在 `notes/stage2-summary.md`：回顾 `bril-opt` 的整体架构（IR 表示、CFG、分析框架、SSA、pass 管理、后端），说明各个 pass 之间的依赖关系，以及哪些设计你会重新做。
