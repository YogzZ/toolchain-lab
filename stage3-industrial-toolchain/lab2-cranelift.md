# Lab 3.2 cranelift：Cranelift 代码生成器与 ISLE 规则

Cranelift 是 Wasmtime 和 `rustc_codegen_cranelift` 使用的代码生成器。这个 lab 跟踪一段 CLIF 经过 Cranelift 编译流程的全过程，把它的 e-graph 优化与你在阶段 2 写的 `bril-opt` 对照，接着**亲手在 RISC-V ISLE 规则里新增一条优化并写 FileCheck 测试验证**，最后用 Cranelift 后端和默认 LLVM 后端对比编译你在阶段 2 写的 `bril-opt`。

## 准备

### 必读

- [Cranelift IR 文档](https://github.com/bytecodealliance/wasmtime/blob/main/cranelift/docs/ir.md)
- [Cranelift e-graph RFC](https://github.com/bytecodealliance/rfcs/blob/main/accepted/cranelift-egraph.md)
- Chris Fallin: [Cranelift's Instruction Selector DSL, ISLE](https://cfallin.org/blog/2023/01/20/cranelift-isle/)
- Chris Fallin: [regalloc2 设计文章](https://cfallin.org/blog/2022/06/09/cranelift-regalloc2/)

### 选读

- [regalloc2 `doc/ION.md`](https://github.com/bytecodealliance/regalloc2/tree/main/doc)
- [ISLE 源码](https://github.com/bytecodealliance/wasmtime/tree/main/cranelift/isle)
- Willsey et al. 2021: *egg: Fast and Extensible Equality Saturation*（POPL）：e-graph 的背景

### 自测

1. CLIF 用 block 参数代替 φ 节点。两种表示可以互相转换吗？
2. e-graph 里的一个 e-class 表示什么？
3. ISLE 规则的左边和右边分别是什么？

## 开始

```bash
git clone https://github.com/bytecodealliance/wasmtime.git
cd wasmtime/cranelift
cargo build --release --bin clif-util
```

`clif-util compile` 可以把 `.clif` 文件编译到指定目标，`--help` 查看打印中间结果的选项。

## 任务

### 任务 1：跟踪编译流程 `中等`

写一段含循环的 CLIF，用 `clif-util` 编译到 `riscv64`，跟踪它经过的阶段：IR 验证 → e-graph 优化 → ISLE 指令选择 → `regalloc2` → 机器码输出。画出流程图，标出每个阶段对应的源码位置，并和你在 Lab 2.7、Lab 2.8 写的 RISC-V 后端逐阶段对照：Cranelift 多做了哪些步骤，`regalloc2` 比你的线性扫描多处理了什么。

<details>
<summary>提示</summary>

- 从 `codegen/src/context.rs` 的 `compile` 函数开始读
- 用 `RUST_LOG=trace` 运行可以看到大量中间输出，配合 `grep` 筛选

</details>

### 任务 2：中端优化对照 `中等`

在 `codegen/src/opts/` 中找出与阶段 2（Lab 2.2–2.5）的 GVN、常量折叠、LICM 对应的实现，说明 e-graph 方法和传统 pass 顺序的区别。

### 任务 3：推导现有 ISLE 规则 `中等`

读 `codegen/src/isa/riscv64` 下的 `.isle` 规则，找出一条把一个 IR 模式映射到多条 RISC-V 指令（或将多个 IR 节点融合成一条指令，对照你在 Lab 2.7 手写的模式匹配）的规则，手工推导它的匹配过程，并用 `clif-util` 验证输出。

### 任务 4：手写一条自定义 RISC-V ISLE 规则 `困难`

在 `codegen/src/isa/riscv64/` 的 `.isle` 文件中亲手实现一条小型的 RISC-V 指令选择或窥孔规则（例如：特定乘以 2 的幂加/减的 `sh*add` 组合（若有对应扩展）、特定常量比较/逻辑取反简化，或先找到一条现有优化规则、理解后补充一种未覆盖的变体模式），编写一条带 `check:` 断言的 `.clif` 测试放进 `filetests/`，跑通测试。

<details>
<summary>提示</summary>

- 先看 `filetests/isa/riscv64/` 下的现有测试格式（用 `clif-util test` 运行单个测试文件非常快，几秒出结果）
- 注意 ISLE 规则的优先级和类型约束（如 `i32` vs `i64` 符号扩展语义），先确保生成的机器指令在所有边界输入上语义等价
- 用 `cargo test -p cranelift-filetests` 或 `cargo run --bin clif-util -- test <测试文件路径>` 验证

</details>

### 任务 5：后端对比 `中等`

用 Cranelift 后端和默认的 LLVM 后端分别编译**你在阶段 2 写的 `bril-opt`**（以及一个计算密集型 Rust 程序），比较两者的编译时间、生成二进制大小和在 Brench 上的运行耗时。

<details>
<summary>提示</summary>

- 安装：`rustup component add rustc-codegen-cranelift-preview --toolchain nightly`
- 使用：`cargo +nightly -Zcodegen-backend rustc --release -- -Zcodegen-backend=cranelift`，或按 [rustc_codegen_cranelift](https://github.com/rust-lang/rustc_codegen_cranelift) README 中当前推荐的方式配置
- 也可以用 debug 模式与 release 模式分别对比两者的编译速度差异，体会 Cranelift 定位为快速开发/JIT 后端的初衷

</details>

## 测试

- 任务 4 新增的 `.clif` FileCheck 测试通过 `clif-util test`，且 `cranelift-codegen` 单元测试无回归
- 记录两种后端编译 `bril-opt` 的耗时与运行性能对比数据

## 思考题

**Question 1.** Cranelift 为什么选择不做 LLVM 那么多的激进优化？它的目标场景是什么？

**Question 2.** e-graph（结合 acyclic e-graph / aegraph）解决了传统 pass 管理中的什么经典难题？它又引入了什么新问题（例如节点膨胀或副作用顺序约束）？

## 完成清单

- [ ] Cranelift 编译流程图、与阶段 2 后端及中端优化的对照写入 `notes/lab3.2-cranelift.md`
- [ ] 任务 4 自定义 RISC-V ISLE 规则实现并通过 `filetests` 测试
- [ ] `bril-opt` 在 Cranelift vs LLVM 下的编译/运行对比数据写入笔记
- [ ] 两道思考题写入笔记
