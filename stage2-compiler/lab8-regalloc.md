# Lab 2.8 regalloc：RISC-V 后端二 —— 寄存器分配与随机差分测试

Lab 2.7 用全溢出分配器打通了从源码到 QEMU 运行的整条链路，但生成的汇编里充斥着大量无意义的栈读写。这个 lab 为后端实现基于活跃区间的**线性扫描寄存器分配器**，再参考工业级编译器测试思路，构建**随机程序生成器 + 自动缩减器（Delta Debugging）**对整个优化器和后端进行上千轮差分压测。

## 准备

### 必读

- *Engineering a Compiler* 第 13 章：寄存器分配
- Poletto, Sarkar 1999: *Linear Scan Register Allocation*（TOPLAS）：本 lab 采用的核心算法
- Yang, Chen, Eide, Regehr 2011: *Finding and Understanding Bugs in C Compilers*（PLDI）：Csmith 论文，差分测试与自动缩减在工业编译器中的标准方法

### 选读

- Wimmer, Franz 2010: *Linear Scan Register Allocation on SSA Form*（CGO）：直接在 SSA 上做线性扫描
- Andrew W. Appel. *Modern Compiler Implementation in ML* 第 11 章：图着色寄存器分配
- Chris Fallin: [regalloc2 设计文章](https://cfallin.org/blog/2022/06/09/cranelift-regalloc2/)：阶段 3 Lab 3.2 会再对照，现在读可以先了解工业分配器比基础线性扫描多做了什么

### 自测

1. 线性扫描算法中「活跃区间」是怎么构造的？为什么跨循环回边的变量区间必须覆盖整个循环体？
2. 线性扫描在什么时候决定溢出（spill）一个变量？通常选择溢出哪个区间？
3. 调用函数前后，caller-saved 寄存器和 callee-saved 寄存器的存在对寄存器分配有什么不同影响？

## 开始

在 `bril-opt` 的 `codegen` 模块中新增 `--regalloc=spill|linear` 开关（默认 `linear`），从而随时可以用 Lab 2.7 的全溢出后端作为黄金对照基准。

## 任务

### 任务 1：线性化与活跃区间计算 `中等`

把函数的机器基本块按一定顺序线性化并给每条机器指令编号，结合 Lab 2.3 的活跃变量分析计算每个虚拟寄存器的活跃区间（或区间集合）。

<details>
<summary>提示</summary>

- 用逆后序（RPO）或把同一循环内的基本块尽量排在一起的顺序线性化，能显著缩短活跃区间并减少伪冲突
- 若一个变量 `v` 在某循环的入口基本块入口处活跃（live-in），则必须把它的活跃区间至少延伸到该循环编号最大的那条指令末尾，否则会在循环后半段被错误覆写
- 如果某个虚拟寄存器在多个不相连区域活跃，简单版可以用单一段 `[first_def, last_use_or_loop_end]` 覆盖（更精细版可以用多段 `LiveRange`）

</details>

### 任务 2：线性扫描寄存器分配 `困难`

实现线性扫描算法，把虚拟寄存器分配到 RISC-V 物理寄存器，分配不到的溢出到栈槽，并保留少量临时寄存器（如 `t0`、`t1`）专门用于加载/写回溢出操作数。

<details>
<summary>提示</summary>

- **两步推进最稳妥**：
  1. 第一步先只拿 callee-saved 寄存器（`s1`–`s11`）做线性扫描。因为被调函数保证恢复它们，跨 `call` 时不用处理 caller-saved 寄存器的保存/恢复，很容易先调通
  2. 第二步再把 caller-saved 寄存器（`a0`–`a7` 除当前传参外、`t2`–`t6`）也纳入分配池：对跨 `call` 依然活跃的区间，要么优先分给 `s*` 寄存器，要么在 `call` 前后生成寄存器保存/恢复指令（或强制在跨调用区间避免使用 `t*`/`a*`）
- 遇到 `Output mismatch` 时，立刻切到 `--regalloc=spill` 跑同一个用例，几秒内就能定位问题是出在寄存器分配还是指令选择

</details>

### 任务 3：随机程序生成器与自动缩减 `中等`

写一个随机 Bril 程序生成器（支持分支、有界循环、函数调用与可选 `mem` 操作）和自动缩减器（Delta Debugger），构成全链路差分测试框架：对随机生成的程序，同时比较 `brili`、未优化后端、完整优化管线（`mem2reg,inline,gvn,licm,memopt,tdce`）+ 线性扫描后端在 QEMU 下的输出。

<details>
<summary>提示</summary>

- 生成器设计关键点：用显式递减计数变量约束所有生成的循环，保证程序一定终止；维护当前已定义且支配当前点的变量列表，保证生成程序满足先定义后使用且不触发除零
- 缩减器（Reducer）做法：一旦发现任一配置输出不一致，写一个循环不断尝试「删掉一个非入口基本块 / 把条件分支改成无条件跳转 / 删掉一条无副作用或无后继使用的指令 / 把某处常量替换」，每次删完跑一遍验证依然能复现错误就保留这次简化，直到无法再缩

</details>

### 任务 4：代码质量对比 `简单`

编写脚本统计并对比 `--regalloc=spill` 与 `--regalloc=linear` 在全部 benchmark 和 `tinyc` 程序上生成机器码的 `ld`/`sd` 访存指令数量、总指令条数与 QEMU 运行结果。

## 测试

- `benchmarks/core`、`benchmarks/mem` 以及 `tinyc` 用例在线性扫描下 100% 与 `brili` 一致
- 随机生成器连续跑 1000 个以上程序（包含带全套优化 pass 的组合）零不一致
- 报告中展示全溢出 vs 线性扫描的 `ld`/`sd` 指令数降幅

## 思考题

**Question 1.** 指令选择在寄存器分配之前做，但指令选择和模式匹配的结果会直接影响寄存器压力（例如融合更多计算或提前展开常量）。两者的顺序能简单互换吗？工业编译器怎么应对这个耦合？

**Question 2.** 你的随机差分测试发现过哪些只靠常规 benchmark 很难测出来的 bug（分别出在中端优化器、指令选择、寄存器分配还是运行时）？简述缩减器帮你定位到的最典型一个案例。

## 挑战

**Challenge 1.** 直接在 SSA 形式上做线性扫描寄存器分配，分配完成后再消除 φ 节点。

**Challenge 2.** 实现基于图着色（Chaitin–Briggs 或 Iterated Register Coalescing）的寄存器分配器，和线性扫描比较代码质量（`ld`/`sd` 数量）与编译耗时。

## 完成清单

- [ ] `--regalloc=linear` 在全部 benchmark 与 `tinyc` 用例上通过差分测试
- [ ] 随机差分测试连续跑通 1000+ 个程序无不一致，并附自动缩减器实现
- [ ] 全溢出 vs 线性扫描的 `ld`/`sd` 对比数据写入笔记
- [ ] 两道思考题写入 `notes/lab2.8-regalloc.md`
- [ ] 写完阶段总结，写入 `notes/stage2-summary.md`
