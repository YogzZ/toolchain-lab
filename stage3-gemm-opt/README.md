# 阶段 3：访存层次与 GEMM 调优

上一阶段：[阶段 2](../stage2-bril-opt/README.md) · [返回课程主页](../README.md) · 下一阶段：[阶段 4](../stage4-toolchain-study/README.md)

这个阶段只研究一个程序：矩阵乘法（GEMM）。先在 CPU 上用 Rust 逐步接近理论峰值，再在 GPU 上用 CUDA 和 Triton 重做一遍。重点有两个：用 Roofline 模型解释每一步优化为什么有效，以及编译器的循环变换能自动完成其中多少工作。

## Labs

| Lab | 内容 | 产出 |
| --- | --- | --- |
| [3.1 roofline](lab1-roofline.md) | 机器建模与朴素 GEMM | Roofline 图、6 种循环顺序对比 |
| [3.2 cpu](lab2-cpu.md) | CPU GEMM | 分块、packing、SIMD micro-kernel、多线程 |
| [3.3 cuda](lab3-cuda.md) | CUDA GEMM | 逐步优化的 kernel 与 `ncu` 分析 |
| [3.4 triton](lab4-triton.md) | Triton 与 MLIR | Triton GEMM、MLIR Toy lowering 笔记 |

## 环境

- Lab 3.1、3.2：一台 x86-64 或 AArch64 的 Linux 机器，安装 Rust stable
- Lab 3.3、3.4：一台带 NVIDIA GPU 的机器，云端按小时租用即可。安装 CUDA Toolkit 和 Nsight Compute（`ncu`），Triton 通过 `pip install triton` 安装

代码放在 `stage3-gemm-opt/cpu-gemm/`（Rust）和 `stage3-gemm-opt/gpu-gemm/`（CUDA / Triton）。

## 评测方式

所有 lab 统一使用下面的规则：

- 数据类型为 `f32`，矩阵规模从 128 扫到 4096
- **正确性**：与朴素实现逐元素比较，相对误差不超过 `1e-3`
- **性能**：报告 GFLOP/s（`2·M·N·K / 时间`），并给出占机器理论峰值的百分比
- 每一版实现都保留下来，不要在原地改。最终画出「优化步骤 vs GFLOP/s」曲线

建议在 Lab 3.1 里先写好计时、校验和画图的评测代码，之后每加一版实现，只需要注册一个新函数。

## 阶段总结

做完 4 个 lab 后写一篇调优报告，放在 `notes/stage3-report.md`：包含 CPU 和 GPU 每一版实现的 GFLOP/s、对应的 Roofline 位置、`ncu` 指标和瓶颈分析，并对比手写优化、Triton 和 MLIR 三种思路分别把哪些工作交给了编译器。
