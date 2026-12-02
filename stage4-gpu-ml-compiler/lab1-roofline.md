# Lab 4.1 roofline：机器建模与朴素 GEMM

优化之前，先确定性能上限。这个 lab 测出机器的计算峰值和内存带宽，画出 Roofline 图，然后实现朴素 GEMM 和它的 6 种循环顺序，用 Roofline 解释它们的性能差异。

## 准备

### 必读

- Williams, Waterman, Patterson 2009: *Roofline: An Insightful Visual Performance Model for Multicore Architectures*（CACM）
- CS:APP 第 6 章：存储器层次、局部性、缓存行。6.6 节「存储器山」与本 lab 的实验直接对应

### 选读

- Ulrich Drepper: [What Every Programmer Should Know About Memory](https://www.akkadia.org/drepper/cpumemory.pdf) 第 3 和第 6 节
- [STREAM benchmark](https://www.cs.virginia.edu/stream/)：内存带宽测量的标准工具

### 自测

1. 什么是算术强度？Roofline 图的横轴和纵轴各是什么？
2. 「拐点」左边的程序受什么限制，右边的呢？
3. 访问一个行优先存储的矩阵时，按行遍历和按列遍历的缓存命中率差多少？

## 开始

```bash
cd stage4-gpu-ml-compiler
cargo new cpu-gemm
```

用 `cargo bench`（配合 `criterion`）或自己写的计时循环测量性能。始终在 `--release` 下运行。

## 任务

### 任务 1：机器参数与 Roofline `中等`

测出或查出：核数、频率、SIMD 宽度、每核 FMA 单元数、各级缓存大小、内存带宽。据此算出单核和全核的理论 FLOP/s 峰值，画出 Roofline 图。

<details>
<summary>提示</summary>

- `lscpu`、`/proc/cpuinfo`、`lstopo` 能给出大部分参数。FMA 单元数需要查 CPU 微架构资料
- 单核 `f32` 峰值 = 频率 × 每周期 FMA 数 × SIMD 宽度（f32 个数）× 2
- 频率会随负载和温度变化。记录测量时的频率，或者在 BIOS 中固定频率
- 用 STREAM 的 Triad 结果作为内存带宽

</details>

### 任务 2：朴素 GEMM 与评测代码 `简单`

实现朴素三重循环 GEMM，并写好评测代码：生成随机矩阵、校验结果、计时、输出 CSV。

<details>
<summary>提示</summary>

- 统一用行优先的一维 `Vec<f32>` 存储矩阵，用 `i * n + j` 索引
- 每个规模多跑几次取中位数，第一次运行当作预热

</details>

### 任务 3：循环顺序 `简单`

尝试全部 6 种循环顺序（ijk、ikj、jik、jki、kij、kji），扫描矩阵规模，画出性能曲线，用访存模式解释差异。

<details>
<summary>提示</summary>

- 分析每种顺序最内层循环对 A、B、C 三个矩阵的访问步长
- 规模越过 L2、L3 容量时曲线会出现台阶，在图上标出对应的缓存大小

</details>

## 测试

- 6 种循环顺序的结果都通过正确性校验
- 性能数据能复现：同一配置两次运行的差异在 5% 以内

## 思考题

**Question 1.** 朴素 GEMM 的算术强度（FLOP / byte）是多少？在 Roofline 图上标出它的位置，它离峰值有多远？

**Question 2.** 结合阶段 2 和阶段 3 的知识思考：编译器为什么通常不会自动把 `ijk` 交换成 `ikj`？Lab 2.3 的数据流分析与 Lab 2.6 / Lab 3.3 的别名分析各自能提供什么信息，还缺什么（例如数组下标的循环依赖分析、数值精度结合律限制与访存代价模型）？

## 完成清单

- [ ] Roofline 图和机器参数表写入笔记
- [ ] 6 种循环顺序的性能曲线写入笔记
- [ ] 两道思考题写入 `notes/lab4.1-roofline.md`
