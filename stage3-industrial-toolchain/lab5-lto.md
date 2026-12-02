# Lab 3.5 lto：ThinLTO 全链路协同

这是通用工具链阶段的最后一个 lab。LTO 让优化跨越编译单元和 crate 的边界。它发生在编译器（LLVM IR、Lab 2.6 的内联、Lab 3.3 的 Pass）和链接器（阶段 1 的 `rv-ld`、Lab 3.1 的 `wild`）的交界处，串联起前三个阶段的全部内容。

## 准备

### 必读

- [ThinLTO: Scalable and Incremental LTO](https://blog.llvm.org/2016/06/thinlto-scalable-and-incremental-lto.html)
- [LLVM LTO 文档](https://llvm.org/docs/LinkTimeOptimization.html)
- [rustc codegen 选项](https://doc.rust-lang.org/rustc/codegen-options/index.html)：`lto`、`codegen-units`、`linker-plugin-lto`、`save-temps`

### 选读

- Johnson, Amini, Li 2017: *ThinLTO: Scalable and Incremental LTO*（CGO）
- [LLVM ThinLTO 文档](https://clang.llvm.org/docs/ThinLTO.html)

### 自测

1. Full LTO 和 ThinLTO 分别在哪一步把多个模块的 IR 放到一起？
2. `codegen-units` 和 LTO 有什么关系？`lto = "thin"` 和 `-C lto=off` 但 `codegen-units > 1` 时，`rustc` 默认做的 crate 内 ThinLTO 有什么区别？
3. 跨 crate 内联在不开 LTO 时可能发生吗？`#[inline]` 起什么作用？

## 开始

准备一个多 crate 的 workspace：一个库 crate 提供若干热路径小函数（故意**不加** `#[inline]`），一个二进制 crate 在热循环里调用它们。

## 任务

### 任务 1：三种模式对比 `中等`

分别以 `-C lto=off`、`thin`、`fat` 构建，比较编译时间、产物大小和运行时间。

### 任务 2：观察跨 crate 内联 `困难`

结合 `-C save-temps` 和 `--emit=llvm-ir` 观察跨 crate 内联发生在哪一步：在哪个中间文件里，库函数的调用第一次被内联掉？对比你在 Lab 2.6 实现的单文件内联和 Lab 3.3 写的 LLVM Pass，说明跨模块边界带来了哪些额外工作。

<details>
<summary>提示</summary>

- `-C save-temps` 会保留各阶段的 bitcode 文件，用 `llvm-dis`（可直接使用本阶段已构建的 `$LLVM_BUILD/bin/llvm-dis`，若版本与系统 `rustc` 内置 LLVM 不同，则从对应版本 LLVM 获取）转成可读的 `.ll`
- 先找到库函数在调用方里的 `call` 指令，再看它在哪个阶段消失
- 用 `objdump -d` 确认最终可执行文件里有没有对应的 `call`

</details>

### 任务 3：观测 `linker-plugin-lto` 边界 `简单`

用 `-C linker-plugin-lto` 配合 `lld`（以及分别用 C/Rust 混编或观察链接器调用参数）查看链接器是如何通过 LLVM LTO 插件驱动 ThinLTO 后端编译并最终链接成 ELF 的。

<details>
<summary>提示</summary>

- 用 `RUSTFLAGS="-C linker-plugin-lto -C linker=clang -C link-arg=-fuse-ld=lld -C link-arg=-Wl,--save-temps"` 观察链接阶段落盘的中间 bitcode 与优化后 `.o`
- 对照 Lab 3.1 的 `wild`，思考为什么支持 LTO 插件对链接器的流水线（符号解析先于 IR 代码生成再回到目标文件链接）是一个巨大的架构挑战

</details>

## 思考题

**Question 1.** ThinLTO 的 summary 里存了什么信息？为什么它能比 Full LTO 更好地并行和增量？

**Question 2.** 如果用 `wild` 这样的高速链接器配合 `linker-plugin-lto`，链接器在 LTO 流程里扮演什么角色？这和你阶段 1 写的 `rv-ld` 流水线有什么本质不同？

## 完成清单

- [ ] ThinLTO 观测报告写入 `notes/lab3.5-lto.md`，包含三种模式的时间、体积和运行时间对比
- [ ] 跨 crate 内联发生的阶段与 `linker-plugin-lto` 观测记录，附中间文件证据
- [ ] 两道思考题写入笔记
- [ ] 写完阶段总结，写入 `notes/stage3-summary.md`
