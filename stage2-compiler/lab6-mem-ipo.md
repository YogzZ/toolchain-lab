# Lab 2.6 mem-ipo：别名分析、内存优化与函数内联

前面几个 lab 处理的几乎都是单函数内的纯标量运算。工业界优化器真正的难点大多集中在两件事上：**指针别名与内存依赖**（决定能不能复用或删掉内存读写），以及**过程间优化**（把调用壁垒打开，让中端优化真正串起来）。这个 lab 实现基础别名分析（Basic AA）、冗余加载/死存储消除，以及基于调用图的函数内联（Inlining）。

## 准备

### 必读

- CS 6120 [Lesson 10: Memory & Alias Analysis](https://www.cs.cornell.edu/courses/cs6120/2023fa/lesson/10/)
- [LLVM AliasAnalysis 文档](https://llvm.org/docs/AliasAnalysis.html)：重点理解 `NoAlias`、`MayAlias`、`MustAlias` 三态查询模型与 Mod/Ref 概念
- *Engineering a Compiler* 第 8–10 章：过程间调用图与函数内联（Inlining）

### 选读

- CS 6120 Lesson 10 扩展阅读：Andersen 指针分析与 Steensgaard 指针分析的流不敏感模型对比

### 自测

1. `NoAlias`、`MayAlias`、`MustAlias` 分别允许编译器做哪些内存优化，又禁止哪些优化？
2. 为什么由两个不同 `alloc` 站点返回且互不逃逸的指针一定满足 `NoAlias`？
3. 为什么函数内联往往被称为“一切优化的使能器（enabling pass）”？

## 开始

在 `bril-opt` 中新建 `alias`、`memopt`、`inline` 模块，支持 `--pass memopt`、`--pass inline`。测试集同时纳入 Bril 仓库的 `benchmarks/mem/*.bril` 和 Lab 2.1 `tinyc` 编写的多函数/指针数组程序。

## 任务

### 任务 1：基础别名分析（Basic AA）`中等`

实现一个基于来源追踪的指针别名分析模块，对外提供 `alias(p, q) -> AliasResult` 查询接口（返回 `NoAlias`、`MayAlias` 或 `MustAlias`）。

<details>
<summary>提示</summary>

- 为函数内每个指针值维护一个抽象地址集合（Points-to Set），元素包括：本函数内的具体分配站点 `Alloc(site_id)`、以及保守的 `Unknown`（函数参数、从内存 `load` 出来的指针、无法静态确定的来源）
- 追踪数据流传播：`id p` 继承 `p` 的集合；`ptradd p off` 仍属于与 `p` 相同的底层分配对象（注意区分「底层对象别名」与「同一地址精确相等」：同对象不同偏移时，只有偏移不同且能确定不相等才能断定 `NoAlias`，否则应返回 `MayAlias`；不同 `Alloc` 站点之间必然 `NoAlias`）
- 同一变量、或者经 `id` / 零偏移 `ptradd` 链可直接等价的指针返回 `MustAlias`
- 任何涉及 `Unknown` 的一对指针查询，保守返回 `MayAlias`（若一个来自未逃逸的局部 `Alloc`，它依然不可能和函数参数 `Unknown` 别名——想清楚为什么这能大幅提升 `tinyc` 程序里的优化精度）

</details>

### 任务 2：基于别名的内存优化 `中等`

利用任务 1 的别名查询结果，实现以下两种内存优化，并（可选）增强 Lab 2.5 的 LICM：

1. **冗余加载消除（RLE / Load Forwarding）**：在同一基本块（或沿支配树向下且中间路径无写障碍）中，若对 `p` 执行 `load` 之前不久刚做过对 `q` 的 `store q val` 或 `load q`，且 `alias(p, q) == MustAlias`，中间没有与 `p` 返回 `MayAlias`/`MustAlias` 的 `store` 或 `call`（以及 `free`），则直接把新 `load` 替换为已有的值。
2. **死存储消除（DSE）**：在同一基本块内，若先后出现 `store p v1` 和 `store q v2`，且 `alias(p, q) == MustAlias`，中间没有任何可能读到 `p` 的 `load` 或 `call`（且 `p` 非全局逃逸或已被后面完全覆盖），则删除前一条 `store p v1`。

<details>
<summary>提示</summary>

- 先在单个基本块内从前往后扫实现 RLE、从后往前扫实现 DSE，逻辑清晰且极易写快照测试
- 跨基本块版本需要处理控制流汇聚时的内存状态，可先通过支配树检查前驱到当前块之间路径上的全部写操作，或限定同一基本块内完成核心要求，把跨块 MemorySSA 思维写进思考题
- 若想增强 Lab 2.5 的 LICM：在确保循环安全执行且指令支配出口时，若一个 `load p` 的地址 `p` 在循环外定义，且循环体内的所有 `store`/`call` 与 `p` 均为 `NoAlias`，则可以把该 `load` 外提到 preheader

</details>

### 任务 3：Call Graph 与函数内联 `中等`

构建跨函数的调用图（Call Graph），实现基于启发式的函数内联 pass（`--pass inline`）。

<details>
<summary>提示</summary>

- 先识别并跳过直接递归或互递归环上的调用边（或设置最大内联深度防止无限展开）
- 设定大小阈值（例如仅内联指令数不超过 30–50 条、或仅被调用一次的内部辅助函数）
- 展开一次 `ret_var = call callee arg1 arg2` 的步骤：
  1. 复制 `callee` 的全部基本块与指令，为所有局部标签和变量名加上唯一前缀（防止和调用者或多次内联冲突）
  2. 把 `callee` 的形式参数用 `id` 绑定到实参 `arg1`、`arg2`
  3. 把 `call` 所在块从 `call` 处劈成两半：前半段直接 `jmp` 到 `callee` 的入口块
  4. 为 `callee` 里的每个 `ret val` 改写成 `ret_var = id val`（如果有返回值）并 `jmp` 到调用块的后半段续接块
- 在内联后运行一轮 `mem2reg`（或 `tdce`），观察原本通过指针或小函数隔离的逻辑立刻被化简

</details>

### 任务 4：Pass 协同评测 `简单`

在 Brench 上对比多组优化顺序（至少包含 `baseline`、`mem2reg+gvn+licm`、`inline+mem2reg+gvn+licm+memopt+tdce`）在 `benchmarks/core`、`benchmarks/mem` 及 `tinyc` 多函数程序上的动态指令数差异，整理成报告表格。

## 测试

- 为 Basic AA、RLE、DSE、Inlining 各自编写至少 4 个 Turnt 快照测试，重点覆盖：
  - 两个不同 `alloc` 互不别名时优化生效
  - 两个参数指针可能别名（`MayAlias`）时优化被正确阻止
  - 递归函数不会被无限内联
- 全部 `benchmarks/core`、`benchmarks/mem` 与 `tinyc` 程序通过 Brench 正确性检验

## 思考题

**Question 1.** 为什么指针一跨越函数参数边界，过程内别名分析往往就不得不退化为 `MayAlias`，而函数内联恰恰能打开这个瓶颈？

**Question 2.** 既然函数内联这么有效，为什么现代编译器不会把所有非递归函数全部内联？从代码体积、指令缓存（I-Cache）、寄存器压力和编译时间四个维度说明原因。

## 挑战

**Challenge.** 把任务 1 升级为简单的过程间 mod/ref 摘要：如果一个函数 `callee` 内部完全不包含任何 `store`、`alloc`、`free`、`print`（纯计算或只读），调用 `callee` 就不会破坏调用方的内存缓存，从而解锁跨 `call` 的 RLE/DSE。

## 完成清单

- [ ] Basic AA、RLE、DSE、Inlining 快照测试（含 `MayAlias` 反例与递归保护）全部通过
- [ ] Brench 上 `benchmarks/core`、`benchmarks/mem` 和 `tinyc` 多函数程序全部正确，并记录 Pass 协同收益数据
- [ ] 两道思考题写入 `notes/lab2.6-mem-ipo.md`
