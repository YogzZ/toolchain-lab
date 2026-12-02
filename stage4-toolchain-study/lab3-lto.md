# Lab 4.3 lto：ThinLTO

上一个：[Lab 4.2 cranelift](lab2-cranelift.md) · [阶段 4](README.md)

这是课程的最后一个 lab。LTO 让优化跨越编译单元和 crate 的边界。它发生在编译器和链接器的交界处，用到前面几个阶段的全部内容。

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
2. `codegen-units` 和 LTO 有什么关系？`lto = "thin"` 和 `-C lto=off` 但 `codegen-units > 1` 时，rustc 默认做的 crate 内 ThinLTO 有什么区别？
3. 跨 crate 内联在不开 LTO 时可能发生吗？`#[inline]` 起什么作用？

## 开始

准备一个多 crate 的 workspace：一个库 crate 提供若干小函数（不加 `#[inline]`），一个二进制 crate 在热循环里调用它们。

## 任务

### 任务 1：三种模式对比 `中等`

分别以 `-C lto=off`、`thin`、`fat` 构建，比较编译时间、产物大小和运行时间。

### 任务 2：观察跨 crate 内联 `困难`

结合 `-C save-temps` 和 `--emit=llvm-ir` 观察跨 crate 内联发生在哪一步：在哪个中间文件里，库函数的调用第一次被内联掉？

<details>
<summary>提示</summary>

- `-C save-temps` 会保留各阶段的 bitcode 文件，用 `llvm-dis` 转成可读的 `.ll`，`llvm-dis` 的版本要与 `rustc --version --verbose` 显示的 LLVM 版本一致
- 先找到库函数在调用方里的 `call` 指令，再看它在哪个阶段消失
- 用 `objdump -d` 确认最终可执行文件里有没有对应的 `call`

</details>

## 思考题

**Question 1.** ThinLTO 的 summary 里存了什么信息？为什么它能比 Full LTO 更好地并行和增量？

**Question 2.** 如果用 wild 这样的链接器配合 `linker-plugin-lto`，链接器在 LTO 流程里扮演什么角色？

## 完成清单

- [ ] ThinLTO 观测报告写入 `notes/lab4.3-lto.md`，包含三种模式的时间、体积和运行时间对比
- [ ] 跨 crate 内联发生的阶段，附中间文件证据
- [ ] 两道思考题写入笔记
- [ ] 写完[课程总结](README.md#阶段总结)
