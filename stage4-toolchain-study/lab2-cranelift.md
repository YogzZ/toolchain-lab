# Lab 4.2 cranelift：Cranelift 代码生成器

上一个：[Lab 4.1 wild](lab1-wild.md) · [阶段 4](README.md) · 下一个：[Lab 4.3 lto](lab3-lto.md)

Cranelift 是 Wasmtime 和 `rustc_codegen_cranelift` 使用的代码生成器。这个 lab 跟踪一段 CLIF 经过 Cranelift 编译流程的全过程，并把它的中端优化和阶段 2 的 pass 对照。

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

写一段含循环的 CLIF，用 `clif-util` 编译到 `riscv64`，跟踪它经过的阶段：IR 验证 → e-graph 优化 → ISLE 指令选择 → regalloc2 → 机器码输出。画出流程图，标出每个阶段对应的源码位置，并和你在 Lab 2.5 写的后端逐阶段对照：Cranelift 多做了哪些步骤，regalloc2 比你的线性扫描多处理了什么。

<details>
<summary>提示</summary>

- 从 `codegen/src/context.rs` 的 `compile` 函数开始读
- 用 `RUST_LOG=trace` 运行可以看到大量中间输出，配合 `grep` 筛选

</details>

### 任务 2：中端优化对照 `中等`

在 `codegen/src/opts/` 中找出与 Lab 2 的 GVN、常量折叠、LICM 对应的实现，说明 e-graph 方法和传统 pass 顺序的区别。

### 任务 3：ISLE 规则 `中等`

读 `codegen/src/isa/riscv64` 下的 `.isle` 规则，找出一条把一个 IR 模式映射到多条 RISC-V 指令的规则，手工推导它的匹配过程，并用 `clif-util` 验证输出。

### 任务 4：后端对比 `中等`

用 Cranelift 后端和默认的 LLVM 后端分别编译 Lab 3.2 的 CPU GEMM，比较编译时间和运行性能。

<details>
<summary>提示</summary>

- 安装：`rustup component add rustc-codegen-cranelift-preview --toolchain nightly`
- 使用：`cargo +nightly -Zcodegen-backend rustc --release -- -Zcodegen-backend=cranelift`，或按 [rustc_codegen_cranelift](https://github.com/rust-lang/rustc_codegen_cranelift) README 中当前推荐的方式配置
- 手写 SIMD intrinsics 版本在 Cranelift 下可能不支持，先用朴素版和分块版对比

</details>

## 思考题

**Question 1.** Cranelift 为什么选择不做 LLVM 那么多的优化？它的目标场景是什么？

**Question 2.** e-graph 解决了传统 pass 管理中的什么问题？它引入了什么新问题？

## 完成清单

- [ ] Cranelift 编译流程图写入笔记
- [ ] e-graph 优化与 Lab 2 的对照、ISLE 规则推导写入 `notes/lab4.2-cranelift.md`
- [ ] 后端对比数据写入笔记
- [ ] 两道思考题写入笔记
