# Lab 3.3 cuda：CUDA GEMM

上一个：[Lab 3.2 cpu](lab2-cpu.md) · [阶段 3](README.md) · 下一个：[Lab 3.4 triton](lab4-triton.md)

这个 lab 在 GPU 上实现 GEMM，按 Simon Boehm 文章的顺序，从朴素 kernel 逐步优化到 cuBLAS 性能的 70% 以上。每一版都用 Nsight Compute 测出瓶颈，再决定下一步优化什么。

## 准备

### 必读

- PMPP 第 1–6 章：重点是第 4 章计算架构与调度、第 5 章存储架构与数据局部性、第 6 章性能考量
- Simon Boehm: [How to Optimize a CUDA Matmul Kernel for cuBLAS-like Performance](https://siboehm.com/articles/22/CUDA-MMM)
- [CUDA Programming Guide](https://docs.nvidia.com/cuda/cuda-programming-guide/)：编程模型和存储层次两部分

### 选读

- PMPP 第 7–10 章
- [CUDA Best Practices Guide](https://docs.nvidia.com/cuda/cuda-c-best-practices-guide/)：合并访存和 occupancy 两节
- [Nsight Compute 文档](https://docs.nvidia.com/nsight-compute/)：各个 section 的指标含义

### 自测

1. grid、block、warp、thread 是什么关系？一个 warp 有多少线程？
2. 什么是全局内存的合并访问？什么是 shared memory 的 bank conflict？
3. occupancy 由哪些资源限制？occupancy 越高性能一定越好吗？

## 开始

```bash
cd stage3-gemm-opt
mkdir -p gpu-gemm && cd gpu-gemm
nvidia-smi        # 确认 GPU 型号
nvcc --version
```

先查出这块 GPU 的 `f32` 峰值 FLOP/s 和显存带宽，画出它的 Roofline 图。cuBLAS 的 `cublasSgemm` 作为基准。

## 任务

### 任务 1：朴素 kernel 与合并访存 `简单`

实现每个线程算一个 C 元素的朴素 kernel，然后调整线程到元素的映射，让全局内存访问合并。

### 任务 2：shared memory 分块 `中等`

每个 block 把 A、B 的子块加载到 shared memory 再计算。

<details>
<summary>提示</summary>

- 加载和计算之间、计算和下一轮加载之间都需要 `__syncthreads()`
- 用 `ncu --section MemoryWorkloadAnalysis` 确认全局内存流量下降

</details>

### 任务 3：线程级分块与向量化访存 `困难`

依次实现 1D 和 2D 线程块分块（每个线程计算多个 C 元素），然后用 `float4` 做向量化访存。

<details>
<summary>提示</summary>

- 每个线程的 C 子块放在寄存器数组里，数组下标必须是编译期常量才不会溢出到 local memory
- 用 `ncu` 的寄存器使用量和 `local load/store` 指标检查是否溢出
- 转置存入 shared memory 的 A 子块可以避免 bank conflict

</details>

### 任务 4：warp tiling `困难`

在 block 和线程之间加一层 warp 级分块，让每个 warp 负责一块连续的输出。

## 测试

- 每一版通过正确性校验
- 每一版记录 GFLOP/s、显存带宽利用率、occupancy 和 `ncu` 报告的主要瓶颈

```bash
ncu --set full -o v3 ./gemm 4096
```

## 思考题

**Question 1.** GPU 上的 shared memory 分块和 CPU 上的 cache tiling 有什么相同和不同？bank conflict 在 CPU 上有对应概念吗？

**Question 2.** 从你的 `ncu` 数据看，最优版本的瓶颈在计算、显存还是指令发射？

## 挑战

**Challenge.** 用 Tensor Core（WMMA 或 `mma.sync`）实现 `f16` 输入、`f32` 累加的版本。

## 完成清单

- [ ] 最优版达到 cuBLAS 的 70% 以上
- [ ] 每一版的 GFLOP/s 和 `ncu` 指标写入笔记
- [ ] 两道思考题写入 `notes/lab3.3-cuda.md`
