# Lab 3.4 llvm-backend：LLVM 后端、TableGen 与 MIR

你在阶段 2（Lab 2.7–2.8）从零写了 RISC-V 后端，在 Lab 3.2 研究了 Cranelift 的 ISLE 和 `regalloc2`。这个 lab 把视野补全到工业界最主流的 LLVM 后端：用 `llc` 和 `MIR` 追踪 SelectionDAG / GlobalISel、`RegAllocGreedy` 与汇编输出的全流程，精读 RISC-V Target 的 TableGen 规则，并**在本地 `llvm-project` 的 RISC-V 后端中做一次真实的小改动并通过 `FileCheck` 验证**。

## 准备

### 必读

- [LLVM Code Generator 文档](https://llvm.org/docs/CodeGenerator.html)：重点读 Target-Independent Code Generation 架构、SelectionDAG 阶段、MachineInstr 与 Register Allocation
- [TableGen 概览](https://llvm.org/docs/TableGen/index.html)：`class`、`def`、`multiclass`、`Pat<...>` 模式匹配语法
- [MIR 格式参考](https://llvm.org/docs/MIRLangRef.html)：`.mir` 机器中间表示文件格式与 `llc -run-pass` 单独调试单个后端 pass 的方法
- 源码阅读：`llvm/lib/Target/RISCV/RISCVInstrInfo.td`

### 选读

- [LLVM GlobalISel 文档](https://llvm.org/docs/GlobalISel/index.html)：为什么 LLVM 在研发下一代全局指令选择框架
- `llvm/lib/Target/RISCV/RISCVISelDAGToDAG.cpp` 与 `RISCVFrameLowering.cpp`

### 自测

1. LLVM 后端依次经过哪几层 IR（LLVM IR → SelectionDAG → MIR → MCInst）？各自解决什么问题？
2. `llc -stop-before=greedy` 和 `llc -run-pass=greedy` 怎样配合使用？
3. RISC-V 的 `.td` 文件里一条 `Pat<...>` 规则是如何变成 C++ 代码参与编译的？

## 开始

直接复用 Lab 3.3 构建的 `llvm-project/build`（无需重编 Clang/MLIR）。改动 `llvm/lib/Target/RISCV/` 下的 `.td` 或 `.cpp` 后，只需增量重编 `llc`：

```bash
cmake --build $LLVM_BUILD -- llc FileCheck
```

增量构建通常在数十秒内完成。

## 任务

### 任务 1：追踪 LLVM RISC-V 后端流水线 `中等`

找一段包含循环、指针偏移和函数调用的 `.ll` 文件，用 `llc -mtriple=riscv64` 追踪完整后端流水线：

```bash
llc -mtriple=riscv64 -print-after-all input.ll -o out.s 2> pipeline.log
llc -mtriple=riscv64 -stop-before=greedy input.ll -o before-ra.mir
llc -mtriple=riscv64 -stop-after=prologepilog input.ll -o after-frame.mir
```

画出 LLVM 后端主干流程图，并在笔记里建立**三方对照表**：把你在阶段 2 自研的 RISC-V 后端、Lab 3.2 的 Cranelift，以及 LLVM 在「中端/后端衔接 IR」「指令选择机制」「寄存器分配算法」「栈帧生成」四个维度逐项对比。

<details>
<summary>提示</summary>

- 重点观察 SelectionDAG 的几个关键阶段：`Initial selection DAG` → `Type-legalized` → `Optimized legalized` → `Selected`（指令选择完成，进入 MachineInstr / MIR）
- 对比 `before-ra.mir`（虚拟寄存器仍处于 MachineSSA 形态，可见 `PHI` 和 `%0:gpr`）和 `after-frame.mir`（物理寄存器已分配，栈槽和 `ADDI $x2, $x2, -xx` 序言结语已插入）

</details>

### 任务 2：精读 `RISCVInstrInfo.td` 与 `llvm-tblgen` `中等`

在 `llvm/lib/Target/RISCV/RISCVInstrInfo.td`（及相关扩展如 `RISCVInstrInfoZbb.td`）中找出至少 2 组指令定义与 `Pat<...>` 模式匹配规则（例如分支融合或复合寻址/位操作），运行 `llvm-tblgen` 生成 DAG ISel 匹配代码并对照阅读，说明一条模式是如何被编译成状态机指令的。

<details>
<summary>提示</summary>

- 查看 build 目录里已经生成的 `build/lib/Target/RISCV/RISCVGenDAGISel.inc`，用 `grep` 搜你找的指令名（如 `BNE`、`ADDI`），看清楚 TableGen 生成的 `MatcherTable` 字节码如何逐节点匹配 DAG

</details>

### 任务 3：动手做一次 RISC-V 后端小改动并写测试 `困难`

在本地 `llvm/lib/Target/RISCV/` 中亲手完成一次有明确可观测变化的小改动，用增量编译后的 `llc` 编译用例并用 `FileCheck` 验证：

推荐方向（任选其一，或在老师/自己探索基础上自定义）：
- **方向 A（TableGen `Pat` 规则）**：在 `RISCVInstrInfo.td` 中找到一组可简化的冗余模式（例如某类尚未覆盖的常数运算/比较/位运算融合，或先刻意注释掉一条非基础 `Pat` 验证汇编退化后再由自己用不同写法重新实现并通过测试）
- **方向 B（MIR 窥孔 Pass）**：在 `RISCV` 后端的 `MachineFunctionPass`（如 `RISCVExpandPseudo` 或新建/扩展一个极简 MIR 窥孔）中识别并化简一条冗余机器指令序列（例如连续冗余寄存器移动或特定条件可合并序列），用 `.mir` 输入配合 `llc -mtriple=riscv64 -run-pass=... | FileCheck` 验证

<details>
<summary>提示</summary>

- 用 `.mir` 作为输入测试后端单个 Pass 时，格式可以直接由 `llc -stop-before=<pass_name> foo.ll -o test.mir` 导出再精简裁剪
- 注意在 `llvm/test/CodeGen/RISCV/` 挑几个相关的现有 `.ll` 测试用例跑一遍 `FileCheck`（或 `llvm-lit`），确认你的改动没有破坏已有功能

</details>

## 测试

- 自己编写的 `.ll` 或 `.mir` 测试用例通过改动后的 `llc ... | FileCheck`
- 至少运行 5 个相关的 `llvm/test/CodeGen/RISCV/` 既有测试无回归

## 思考题

**Question 1.** 为什么 LLVM 经典的 SelectionDAG 只能以单个基本块为单位构建和匹配？新一代的 GlobalISel 试图解决它的什么根本问题？对比 Lab 3.2 Cranelift 的 ISLE，你更喜欢哪套设计，为什么？

**Question 2.** 观察 `before-ra.mir` 到 `after-ra.mir` 的变化：`RegAllocGreedy` 相比你在 Lab 2.8 实现的线性扫描，在「活跃区间拆分（live range splitting）」「寄存器合并（coalescing）」和「溢出代价模型」上多做了哪些工作？

## 完成清单

- [ ] 自研后端 vs Cranelift vs LLVM 三方对比表写入 `notes/lab3.4-llvm-backend.md`
- [ ] `RISCVInstrInfo.td` 与 `RISCVGenDAGISel.inc` 阅读笔记写入笔记
- [ ] 任务 3 的 RISC-V 后端改动完成增量编译，并通过自写及现有 `FileCheck` 测试
- [ ] 两道思考题写入笔记
