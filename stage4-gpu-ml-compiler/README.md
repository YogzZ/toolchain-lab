# 阶段 4：访存层次、GPU 算子与 ML 编译器

带着前三个阶段的完整编译器、LLVM 优化与后端知识，这个阶段进入性能工程与异构/ML 编译器领域：先用 Roofline 模型和访存层次在 CPU 上把矩阵乘法（GEMM）调优到理论峰值一半以上，再对照 LLVM 的优化诊断看编译器为何没能自动做到；接着在 GPU 上用 CUDA 和 Triton 重做一遍；最后回到本地 CPU 上复用阶段 3 构建的 `llvm-project`，在 MLIR 里用 C++ 编写自己的 IR Rewrite Pass。

## Labs

| Lab | 内容 | 产出 |
| --- | --- | --- |
| [4.1 roofline](lab1-roofline.md) | 机器建模与朴素 GEMM | Roofline 图、6 种循环顺序对比 |
| [4.2 cpu](lab2-cpu.md) | CPU GEMM 与优化诊断 | 分块、packing、SIMD、多线程与 LLVM remarks 分析 |
| [4.3 cuda](lab3-cuda.md) | CUDA GEMM | 逐步优化的 kernel 与 `ncu` 分析 |
| [4.4 triton](lab4-triton.md) | Triton GPU 编译器 | Triton GEMM、`TTIR→PTX` 追踪、算子融合分析 |
| [4.5 mlir](lab5-mlir.md) | MLIR Dialect 与 C++ Pass | Toy lowering、Affine 对照、自定义 C++ MLIR Pass |

## 环境

本阶段明确区分 CPU 与 GPU 机器，避免在按小时租用的 GPU 上浪费编译时间：

- **本地 CPU 机器（Lab 4.1、4.2、4.5）**：
  - Lab 4.1、4.2：一台 x86-64 或 AArch64 的 Linux 机器，安装 Rust stable
  - Lab 4.5（MLIR）：**直接在本地 CPU 机器上复用阶段 3 构建好的 `llvm-project/build`**（已经包含 `mlir-opt`、`toyc-ch5` 与 MLIR CMake 开发头文件），不要在云端 GPU 实例上重新全量编译 LLVM
- **云端 / 本地 NVIDIA GPU 机器（仅 Lab 4.3、4.4）**：
  - 安装 CUDA Toolkit 与 Nsight Compute（`ncu`），Triton 通过 `pip install triton torch` 安装

代码放在 `stage4-gpu-ml-compiler/cpu-gemm/`（Rust）、`stage4-gpu-ml-compiler/gpu-gemm/`（CUDA / Triton）和 `stage4-gpu-ml-compiler/mlir-pass/`（C++）。

## 评测方式

所有 GEMM 实验统一使用下面的规则：

- 数据类型为 `f32`，矩阵规模从 128 扫到 4096
- **正确性**：与朴素实现逐元素比较，相对误差不超过 `1e-3`
- **性能**：报告 GFLOP/s（`2·M·N·K / 时间`），并给出占机器理论峰值的百分比
- 每一版实现都保留下来，不要在原地改。最终画出「优化步骤 vs GFLOP/s」曲线

建议在 Lab 4.1 里先写好计时、校验和画图的评测代码，之后每加一版实现，只需要注册一个新函数。

## 阶段总结与课程总结

做完 5 个 lab 后完成两份总结：
1. **阶段调优报告**（`notes/stage4-report.md`）：汇总 CPU 和 GPU 每一版实现的 GFLOP/s、对应的 Roofline 位置、`ncu` 指标与瓶颈分析，并对比手写优化、Triton 和 MLIR 三种思路分别把哪些工作交给了编译器。
2. **全课总览**（`notes/course-summary.md`）：串起四个阶段 23 个 lab，讲清一段高级语言代码和一段张量/算子程序，各自经过哪些编译、优化、链接与运行时环节最终在 CPU / GPU 上高效执行。
