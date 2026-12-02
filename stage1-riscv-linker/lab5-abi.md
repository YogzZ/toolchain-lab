# Lab 1.5 abi：ABI 分层

前几个 lab 处理的是指令集和目标文件层面的约定。这个 lab 研究更上一层的问题：不同语言之间、同一个库的不同版本之间怎样保持二进制兼容，以及 Rust 为什么不提供稳定 ABI。

## 准备

### 必读

- [Swift Library Evolution](https://github.com/swiftlang/swift/blob/main/docs/LibraryEvolution.rst)
- Aria Desires: [How Swift Achieved Dynamic Linking Where Rust Couldn't](https://faultlore.com/blah/swift-abi/)
- [The Rust Reference: Type layout](https://doc.rust-lang.org/reference/type-layout.html)：默认表示和 `#[repr(C)]` 的区别

### 选读

- MaskRay: [Dependency related linker options](https://maskray.me/blog/2021-06-13-dependency-related-linker-options)
- [Itanium C++ ABI](https://itanium-cxx-abi.github.io/cxx-abi/abi.html)：名字修饰、vtable 布局两部分
- Drepper, *How To Write Shared Libraries* 第 3 章：符号版本

### 自测

1. 一个 C 库给结构体加字段，哪些情况下旧的调用方二进制仍然能用？
2. Rust 默认的结构体布局有什么保证，没有什么保证？
3. Swift 的 resilient 类型，调用方在编译期不知道它的大小，那它怎么在栈上分配这个值？

## 开始

```bash
cd stage1-riscv-linker
cargo new --lib abi-demo
```

在 `Cargo.toml` 中设置 `crate-type = ["cdylib"]`。这个 lab 在本机架构上做即可，不需要交叉编译。

## 任务

### 任务 1：分层图 `简单`

画一张分层图，从下到上依次是：ISA 与调用约定、ELF 与动态链接器、C ABI、语言运行时 ABI（Swift resilience、Rust 的不稳定 ABI、C++ Itanium ABI 与 `.eh_frame` / personality routine 异常栈展开）。每层标出它保证什么、由谁实现（硬件、编译器、链接器、加载器、运行时）。

### 任务 2：破坏 ABI `中等`

在 `abi-demo` 里用 `#[repr(C)]` 定义一个结构体，通过 `extern "C"` 函数创建、读取它，再写一个 C 程序调用这些函数。然后给结构体加一个字段，只重新编译 Rust 库，不重新编译 C 程序，观察会发生什么。再改成「C 侧只持有不透明指针」的接口，重复实验。

<details>
<summary>提示</summary>

- 导出函数用 `#[no_mangle] pub extern "C" fn`（2024 edition 写作 `#[unsafe(no_mangle)]`）
- 头文件可以手写，也可以用 `cbindgen` 生成
- 运行 C 程序时用 `LD_LIBRARY_PATH=target/debug`
- 第一种接口里，让 C 侧在栈上分配结构体并按值传递，问题最明显

</details>

## 思考题

**Question 1.** 不透明指针方案解决了任务 2 的什么问题，付出了什么代价？Swift 的 resilience 机制和它有什么相同和不同？

**Question 2.** Rust 为什么不承诺稳定 ABI？如果要承诺，至少要固定哪些东西（包括类型布局、泛型/单态化、trait object vtable、panic 栈展开机制等）？回顾 Lab 1.1 和 Lab 1.2 中看到的 `.cfi_*` 与 `.eh_frame`，它们在语言运行时层的零开销异常/panic 展开里扮演什么角色？

## 完成清单

- [ ] 分层图写入笔记
- [ ] 任务 2 两种接口的实验记录写入笔记
- [ ] 两道思考题写入 `notes/lab1.5-abi.md`
- [ ] 写完阶段总结，写入 `notes/stage1-summary.md`
