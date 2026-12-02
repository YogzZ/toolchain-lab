# Lab 4.1 wild：wild 链接器

[阶段 4](README.md) · 下一个：[Lab 4.2 cranelift](lab2-cranelift.md)

wild 是用 Rust 写的链接器，以链接速度为主要目标，并计划支持增量链接。这个 lab 先测量它的链接速度，再阅读它的流水线和布局代码，和 Lab 1.3 的 `rv-ld` 对照。

## 准备

### 必读

- [wild `DESIGN.md`](https://github.com/davidlattimore/wild/blob/main/DESIGN.md)
- wild 仓库 README，以及其中链接的 David Lattimore 的博客和演讲
- 复习自己在 Lab 1.3、Lab 1.4 的笔记

### 选读

- [mold 设计说明](https://web.archive.org/web/20260709080819/https://github.com/rui314/mold/blob/main/docs/design.md)（archive.org 存档，原文件已从仓库移除）：另一个以速度为目标的链接器，可以和 wild 对比
- MaskRay 博客中关于 lld 和链接器性能的文章

### 自测

1. Lab 1.3 里的五个步骤（读入、符号解析、布局、重定位、写出）中，哪些可以并行？并行的粒度可以是什么？
2. 链接一个大型 Rust 项目时，时间主要花在哪里？
3. DESIGN.md 里 wild 的主要阶段有哪些？

## 开始

```bash
git clone https://github.com/davidlattimore/wild.git
cd wild
cargo build --release
```

准备一个中等规模的 Rust 项目做测试，例如 `ripgrep`。用 `RUSTFLAGS="-C link-arg=--ld-path=<wild 路径>"` 或 wild README 里给出的方式让 `rustc` 使用 wild。

## 任务

### 任务 1：链接时间对比 `简单`

分别用 GNU ld、lld、mold、wild 链接同一个项目，比较链接时间。只测链接步骤，不要把编译时间算进去。

<details>
<summary>提示</summary>

- `cargo build` 之后，用 `cargo rustc -- --print link-args` 拿到链接命令，再单独重复执行这条命令计时
- 用 `hyperfine` 多次运行取统计值

</details>

### 任务 2：流水线图 `中等`

画出 wild 从读入输入文件到写出输出文件的流水线，标出每个阶段对应的源文件和主要数据结构。

<details>
<summary>提示</summary>

- 从 `libwild/src/lib.rs` 的入口函数开始，跟着调用链往下读
- wild 支持输出各阶段耗时，用它给流水线图标上每个阶段的时间占比

</details>

### 任务 3：精读 `layout.rs` `困难`

回答：段如何合并？地址如何分配？哪些步骤是并行的，并行的粒度是什么？和 `rv-ld` 的布局逻辑对比。

### 任务 4：重定位 `中等`

找出 wild 处理 x86-64 或 RISC-V 重定位的代码，和你在 Lab 1.3、1.4 的实现对比：数据结构、错误处理、relaxation 的做法有什么不同？

## 思考题

**Question 1.** wild 为了并行做了哪些数据结构上的取舍？哪些步骤天然串行？

**Question 2.** 增量链接需要保存哪些状态？wild 的设计为增量链接预留了什么？

## 挑战

**Challenge.** 在 wild 的 issue 列表中挑一个适合新人的问题，提交 PR 或写出实验补丁。

## 完成清单

- [ ] 链接时间对比数据写入笔记
- [ ] 流水线图和 `layout.rs` 阅读笔记写入 `notes/lab4.1-wild.md`
- [ ] 两道思考题写入笔记
