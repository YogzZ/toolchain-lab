# Lab 3.2 cpu：CPU GEMM

上一个：[Lab 3.1 roofline](lab1-roofline.md) · [阶段 3](README.md) · 下一个：[Lab 3.3 cuda](lab3-cuda.md)

这个 lab 按 BLIS / GotoBLAS 的思路，依次加入分块、packing、手写 SIMD micro-kernel 和多线程，把 Rust GEMM 的单线程性能提升到理论峰值的一半以上。最后和编译器的自动向量化结果对比。

## 准备

### 必读

- Goto, van de Geijn: [Anatomy of High-Performance Matrix Multiplication](https://www.cs.utexas.edu/~flame/pubs/GotoTOMS_revision.pdf)：五层循环结构和每层分块参数的选择依据
- Simon Boehm: [Fast Multidimensional Matrix Multiplication on CPU from Scratch](https://siboehm.com/articles/22/Fast-MMM-on-CPU)

### 选读

- [flame/how-to-optimize-gemm](https://github.com/flame/how-to-optimize-gemm)：逐步优化的 C 实现，可对照
- Rust [`std::arch`](https://doc.rust-lang.org/std/arch/index.html)：x86-64 的 AVX2 / AVX-512 或 AArch64 的 NEON intrinsics
- [Rayon](https://github.com/rayon-rs/rayon) 文档
- [cargo-show-asm](https://github.com/pacak/cargo-show-asm)：提供 `cargo asm` 命令，查看单个函数的汇编

### 自测

1. Goto 论文里 `mc`、`kc`、`nc` 三个参数分别由哪一级缓存决定？
2. 为什么要把 A 和 B 的子块复制（pack）成连续的内存？复制本身的开销为什么可以忽略？
3. micro-kernel 的 `mr × nr` 由什么约束决定？

## 开始

继续在 Lab 3.1 的 `cpu-gemm` 项目里添加新版本。在 `.cargo/config.toml` 中设置 `rustflags = ["-C", "target-cpu=native"]`。

## 任务

### 任务 1：cache tiling `简单`

加入分块，扫描块大小，找出最优值，并与缓存大小对应起来。

### 任务 2：packing 与 micro-kernel `困难`

按 Goto 论文实现五层循环、A / B 的 packing，并用 `std::arch` 的 SIMD intrinsics 手写 micro-kernel。

<details>
<summary>提示</summary>

- 先写一个标量版 micro-kernel，用它校验 SIMD 版的结果
- micro-kernel 里 C 的 `mr × nr` 子块全程留在寄存器里，k 循环结束后才写回
- 用 `#[target_feature(enable = "avx2,fma")]` 标注函数，调用处用 `is_x86_feature_detected!` 检查
- 矩阵边长不是 `mr` / `nr` 整数倍时，packing 阶段补零是最简单的处理

</details>

### 任务 3：多线程 `中等`

用 Rayon 并行化，测量强扩展性：固定规模，线程数从 1 增加到核数。

<details>
<summary>提示</summary>

- 并行化 `jc` 或 `ic` 循环。想清楚哪一层并行时，线程之间共享的 packed 缓冲区最少
- 超线程和睿频会让扩展曲线变形，记录测量条件

</details>

### 任务 4：对比自动向量化 `中等`

用 `-C opt-level=3 -C target-cpu=native` 编译朴素版本和分块版本，用 `cargo asm` 或 `objdump` 查看关键循环的汇编，和你的手写版本对比。

## 测试

- 所有版本通过正确性校验
- 单线程版本在 `n = 2048` 时达到理论单核峰值的 50% 以上

## 思考题

**Question 1.** 分块之后的算术强度变成多少？在 Lab 3.1 的 Roofline 图上标出它，和朴素版本对比。

**Question 2.** Lab 2 里的 LICM 能把 GEMM 最内层循环的哪些计算外提？编译器为什么一般不会自动做 tiling？

## 挑战

**Challenge.** 和 OpenBLAS 或 BLIS 的 `sgemm` 对比，分析剩下的差距来自哪里。

## 完成清单

- [ ] 单线程达到理论峰值的 50% 以上
- [ ] 「优化步骤 vs GFLOP/s」曲线和强扩展曲线写入笔记
- [ ] 两道思考题写入 `notes/lab3.2-cpu.md`
