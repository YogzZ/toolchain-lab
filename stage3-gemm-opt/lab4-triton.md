# Lab 3.4 triton：Triton 与 MLIR

上一个：[Lab 3.3 cuda](lab3-cuda.md) · [阶段 3](README.md) · 下一阶段：[阶段 4](../stage4-toolchain-study/README.md)

前两个 lab 的优化都是手写的。这个 lab 研究两种把优化交给编译器的方法：Triton 让程序员写块级程序，块内调度交给编译器；MLIR 用多层 dialect 逐步 lowering，循环变换在 `affine` 层完成。

## 准备

### 必读

- [Triton 教程](https://triton-lang.org/main/getting-started/tutorials/index.html)：Vector Addition、Fused Softmax、Matrix Multiplication 三篇
- [MLIR Toy 教程](https://mlir.llvm.org/docs/Tutorials/Toy/) 第 1–5 章

### 选读

- Tillet, Kung, Cox 2019: *Triton: An Intermediate Language and Compiler for Tiled Neural Network Computations*（MAPL）
- [MLIR Affine dialect 文档](https://mlir.llvm.org/docs/Dialects/Affine/)
- [MLIR 语言参考](https://mlir.llvm.org/docs/LangRef/)：operation、region、block 的概念

### 自测

1. Triton kernel 里的 `tl.program_id` 对应 CUDA 的什么概念？Triton 程序员不再需要管理哪些东西？
2. MLIR 里的 dialect 是什么？Toy 教程的 lowering 经过了哪些 dialect？
3. `affine.for` 和普通的 `scf.for` 有什么区别？

## 开始

```bash
pip install triton torch
```

MLIR Toy 需要从源码构建 LLVM 并打开 `-DLLVM_ENABLE_PROJECTS=mlir` 和 `-DLLVM_BUILD_EXAMPLES=ON`，按 [MLIR Getting Started](https://mlir.llvm.org/getting_started/) 操作。构建耗时较长，可以和 Triton 部分并行进行。

## 任务

### 任务 1：Triton GEMM `中等`

用 Triton 写 GEMM，用 `triton.autotune` 调 `BLOCK_SIZE_M/N/K`、`num_warps`、`num_stages` 等参数，和 Lab 3.3 的 CUDA 最优版以及 cuBLAS 对比。

<details>
<summary>提示</summary>

- 从官方 Matrix Multiplication 教程出发，先确认它在你的 GPU 上的结果，再自己改写
- 设置 `MLIR_ENABLE_DUMP=1` 或查看 kernel 的 `asm` 属性，可以看到 Triton 生成的中间 IR 和 PTX

</details>

### 任务 2：MLIR Toy `中等`

跟着 Toy 教程做完第 1–5 章，每章运行教程给出的示例，并用 `-emit=mlir`、`-emit=mlir-affine` 等选项查看各阶段的 IR。

### 任务 3：affine 与手工变换的对应 `中等`

写一个 Toy 程序做矩阵乘法，lowering 到 `affine` 层后，用 `mlir-opt` 的 affine pass（例如循环分块、循环交换）处理它，把结果和 Lab 3.2 里手工做的变换一一对应。

<details>
<summary>提示</summary>

- `mlir-opt --help | grep affine` 列出可用的 affine pass
- 记录哪些手工变换有对应的 pass、哪些没有

</details>

## 测试

- Triton GEMM 通过正确性校验，并给出与 CUDA 最优版、cuBLAS 的性能对比
- Toy 第 1–5 章的示例都能运行

## 思考题

**Question 1.** Triton 让程序员写块级程序、编译器负责块内调度。和手写 CUDA 相比，它放弃了哪些控制权？

**Question 2.** Lab 3.2 里的 packing 能在 `affine` dialect 里表达吗？为什么？

## 完成清单

- [ ] Triton GEMM 性能对比写入笔记
- [ ] Toy 的 lowering 路径和 affine 变换对应表写入笔记
- [ ] 两道思考题写入 `notes/lab3.4-triton.md`
- [ ] 写完[阶段总结](README.md#阶段总结)
