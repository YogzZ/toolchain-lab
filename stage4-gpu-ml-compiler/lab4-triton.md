# Lab 4.4 triton：Triton GPU 编译器

Lab 4.3 用 CUDA 手写了每一层的线程映射、shared memory 搬运和 bank conflict 消除。这个 lab 转入现代 AI 算子编译器 Triton：程序员只写块（Tile）级语义，块内的线程布局、shared memory 排布、软件流水线与指令调度全部交由 Triton 编译器自动降级生成。你将实测 Triton GEMM 性能、完整追踪它的多层 IR Lowering，并动手量化算子融合（Kernel Fusion）的收益。

## 准备

### 必读

- [Triton 教程](https://triton-lang.org/main/getting-started/tutorials/index.html)：Vector Addition、Fused Softmax、Matrix Multiplication 三篇
- Tillet, Kung, Cox 2019: *Triton: An Intermediate Language and Compiler for Tiled Neural Network Computations*（MAPL）：重点理解 blocked/tiled IR 与编译器自动调度

### 选读

- MLIR GPU / NVVM Lowering 概述（为 Lab 4.5 铺垫）

### 自测

1. Triton kernel 里的 `tl.program_id` 对应 Lab 4.3 CUDA 中的什么概念？Triton 程序员不再需要手工管理哪些硬件细节？
2. `triton.autotune` 中的 `num_warps` 和 `num_stages` 各自控制编译器生成代码的什么行为？
3. 为什么把两个逐元素操作或 Softmax 融合成一个 kernel 能大幅提升运行速度？

## 开始

在 GPU 机器的 `stage4-gpu-ml-compiler/gpu-gemm/` 下准备 Python 环境：

```bash
pip install triton torch
```

## 任务

### 任务 1：Triton GEMM 与自动调优 `中等`

用 Triton 实现 `f32`（及可选 `f16`）GEMM，用 `@triton.autotune` 调优 `BLOCK_SIZE_M/N/K`、`GROUP_SIZE_M`、`num_warps`、`num_stages` 等参数，并与 Lab 4.3 的 CUDA 最优版及 cuBLAS 对比性能曲线。

<details>
<summary>提示</summary>

- 从官方 Matrix Multiplication 教程出发，先在你的 GPU 上跑通基准，理解 `GROUP_SIZE_M` 的 L2 cache 局部性分组原理，再自行改写调参
- `triton.testing.do_bench` 是比普通 `time.time` 更可靠的 CUDA event 测时工具

</details>

### 任务 2：追踪 Triton 多层 IR Lowering `中等`

打开编译器转储开关，完整追踪一次 Triton GEMM 编译从高层 IR 到 GPU 机器码的全链路：`TTIR`（Triton IR）→ `TTGIR`（TritonGPU IR）→ `LLVM IR`（NVPTX）→ `PTX`。找出关键片段写进笔记，与 Lab 4.3 手写的优化一一对应。

<details>
<summary>提示</summary>

- 在运行脚本前设置环境变量 `MLIR_ENABLE_DUMP=1`，或直接打印编译后 kernel 对象的 `.asm['ttir']`、`.asm['ttgir']`、`.asm['llir']`、`.asm['ptx']`
- 重点在 `TTGIR` 中寻找以下证据：
  1. `triton_gpu.blocked` / `triton_gpu.shared` / `triton_gpu.dot_op` 布局属性如何取代手工索引计算
  2. shared memory 中的 swizzle 参数（消除 Lab 4.3 遇到的 bank conflict）
  3. 当 `num_stages > 1` 时，编译器自动插入的 `async_copy` / 软件流水线预取缓冲区（对应多级流水线）

</details>

### 任务 3：算子融合（Kernel Fusion）实验 `简单`

实现一个融合算子（Fused Softmax，或在 GEMM kernel 尾部直接融合 `+ Bias + ReLU` 的 epilogue），对比「PyTorch 逐算子拆开调用（多个独立 kernel）」与「Triton 单 kernel 融合」在执行耗时、显存流量（用 `ncu` 或理论读写字节数估算）和 Roofline 算术强度上的变化。

## 测试

- Triton GEMM 和融合算子均通过与参考实现的数值校验
- 笔记中包含与 Lab 4.3 CUDA 最优版、cuBLAS 的性能对比表，以及 `TTIR → TTGIR → LLVM IR → PTX` 关键 pass 的对应分析

## 思考题

**Question 1.** Triton 让程序员写块级程序、编译器负责块内调度。和 Lab 4.3 手写 CUDA 相比，它放弃了哪些底层控制权？在什么情况下手写 CUDA / CUTLASS 依然不可替代？

**Question 2.** 从 Lab 4.1 的 Roofline 模型出发解释：为什么算子融合对访存受限（memory-bound）的算子加速显著，而对原本就计算受限（compute-bound）的超大矩阵 GEMM 收益相对有限？

## 完成清单

- [ ] Triton GEMM 性能对比写入笔记
- [ ] `TTIR → TTGIR → LLVM IR → PTX` 追踪记录及与 Lab 4.3 对应的分析写入笔记
- [ ] 算子融合对比数据与两道思考题写入 `notes/lab4.4-triton.md`
