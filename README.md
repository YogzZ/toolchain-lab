# toolchain-lab

一门用 Rust 动手学编译器、链接器和 GPU 算子的自学课程。

课程形式参照 MIT 6.S081 和 6.5840：每个 lab 一份讲义，先给学习材料，再给分级任务、提示和测试方法。课程分 4 个阶段，从 RISC-V 汇编和 ELF 开始，经过中端优化和代码生成，最后阅读工业级链接器和代码生成器的源码。

![Rust](https://img.shields.io/badge/lang-Rust-orange?logo=rust)
![RISC-V](https://img.shields.io/badge/target-RISC--V-blue)
![Platform](https://img.shields.io/badge/platform-Ubuntu-E95420?logo=ubuntu)

## 目录

- [课程定位](#课程定位)
- [Labs](#labs)
- [怎么做一个 lab](#怎么做一个-lab)
- [先修要求](#先修要求)
- [快速开始](#快速开始)
- [仓库结构](#仓库结构)
- [后续方向](#后续方向)
- [综合参考资料](#综合参考资料)

## 课程定位

这门课的目标是建立工具链各方向共用的知识框架。一段代码从源码到在硬件上运行，中间的每一层，你都会亲手实现一遍，或者读过它的工业实现。

课程优先保证广度，涉及链接器、中端优化、代码生成、性能工程、GPU 编译和工业源码。每个方向的深度定在两点：能读懂这个方向的工业代码，能和这个方向的工程师讨论设计。深入某个方向需要在课程之外继续，参见[后续方向](#后续方向)。

lab 的选题来自业界的日常工作：

| 业界工作 | 对应 lab |
| --- | --- |
| 排查链接错误、符号冲突、重定位溢出 | 1.2、1.3 |
| 分析动态库加载和启动开销，配置 RELRO 等安全加固 | 1.4 |
| 维护 FFI 接口，处理库升级时的二进制兼容 | 1.5 |
| 编写和调试优化 pass，评估优化效果 | 2.1–2.4 |
| 给 IR 接新目标的后端，用差分测试保证正确 | 2.5 |
| 性能建模和算子调优 | 3.1–3.3 |
| 用 Triton / MLIR 开发 ML 编译器 | 3.4 |
| 读懂并修改大型工具链代码库 | 4.1、4.2 |
| 调整构建配置（LTO、`codegen-units`）来权衡编译时间和运行性能 | 4.3 |

## Labs

### [阶段 1：RISC-V 与链接器](stage1-riscv-linker/README.md)

| Lab | 内容 | 产出 |
| --- | --- | --- |
| [1.1 asm](stage1-riscv-linker/lab1-asm.md) | RISC-V 汇编与调用约定 | 手写汇编 `fib`、链接前后指令对比 |
| [1.2 elf](stage1-riscv-linker/lab2-elf.md) | ELF 目标文件格式 | `rv-readelf` |
| [1.3 ld](stage1-riscv-linker/lab3-ld.md) | 静态链接 | `rv-ld` 迷你静态链接器 |
| [1.4 dyn](stage1-riscv-linker/lab4-dyn.md) | 动态链接与 linker relaxation | PLT/GOT 跟踪笔记、`rv-ld` relaxation |
| [1.5 abi](stage1-riscv-linker/lab5-abi.md) | ABI 分层 | 分层图、`cdylib` ABI 破坏实验 |

### [阶段 2：中端优化与代码生成](stage2-bril-opt/README.md)

| Lab | 内容 | 产出 |
| --- | --- | --- |
| [2.1 local](stage2-bril-opt/lab1-local.md) | CFG 与局部优化 | CFG、TDCE、LVN |
| [2.2 dataflow](stage2-bril-opt/lab2-dataflow.md) | 数据流分析框架 | 通用 worklist 求解器与三个分析 |
| [2.3 ssa](stage2-bril-opt/lab3-ssa.md) | 支配树与 SSA | `to-ssa`、`from-ssa` |
| [2.4 loop](stage2-bril-opt/lab4-loop.md) | 循环优化与全局值编号 | LICM、GVN、Brench 报告 |
| [2.5 codegen](stage2-bril-opt/lab5-codegen.md) | RISC-V 后端 | 指令选择、线性扫描寄存器分配、差分测试 |

### [阶段 3：访存层次与 GEMM 调优](stage3-gemm-opt/README.md)

| Lab | 内容 | 产出 |
| --- | --- | --- |
| [3.1 roofline](stage3-gemm-opt/lab1-roofline.md) | 机器建模与朴素 GEMM | Roofline 图、6 种循环顺序对比 |
| [3.2 cpu](stage3-gemm-opt/lab2-cpu.md) | CPU GEMM | 分块、packing、SIMD micro-kernel、多线程 |
| [3.3 cuda](stage3-gemm-opt/lab3-cuda.md) | CUDA GEMM | 逐步优化的 kernel 与 `ncu` 分析 |
| [3.4 triton](stage3-gemm-opt/lab4-triton.md) | Triton 与 MLIR | Triton GEMM、MLIR Toy lowering 笔记 |

### [阶段 4：工业级 Rust 工具链源码](stage4-toolchain-study/README.md)

| Lab | 内容 | 产出 |
| --- | --- | --- |
| [4.1 wild](stage4-toolchain-study/lab1-wild.md) | wild 链接器 | 流水线图、`layout.rs` 阅读笔记、链接时间对比 |
| [4.2 cranelift](stage4-toolchain-study/lab2-cranelift.md) | Cranelift 代码生成器 | 编译流程图、e-graph 与 ISLE 阅读笔记 |
| [4.3 lto](stage4-toolchain-study/lab3-lto.md) | ThinLTO | 三种 LTO 模式的观测报告 |

lab 之间有依赖，建议按顺序做：

- Lab 2.5 生成的代码用 Lab 1.3 写的链接器链接
- 阶段 4 拿你写的链接器、优化器和后端对照工业实现
- Lab 3.2 的 GEMM 在 Lab 4.2 中用作测试程序

## 怎么做一个 lab

每份讲义的结构相同：

1. **准备**：开工前要读的材料，分「必读」和「选读」，并给出几道自测题。如果自测题答不上来，先回到材料，再开始写代码。
2. **开始**：环境、目录和起步命令。
3. **任务**：需要写代码或做实验的部分。每个任务标有难度：
   - `简单`：照着提示几十分钟到一两小时能完成
   - `中等`：需要先想清楚设计，通常要调试
   - `困难`：涉及较多边界情况，或需要读外部源码
4. **提示**：每个任务下面的折叠列表。先自己试，卡住了再看。
5. **测试**：判断任务是否完成的具体命令或指标。
6. **思考题**：用文字回答，写进这个 lab 的笔记。
7. **挑战**：可选的加深任务，不影响完成判定。
8. **完成清单**：全部勾选即视为完成这个 lab。

代码放在对应阶段目录下（例如 `stage1-riscv-linker/rv-ld/`），笔记放在 [`notes/`](notes/)，模板见 [`notes/README.md`](notes/README.md)。

## 先修要求

- **Rust**：能独立写几百行的命令行程序，熟悉所有权、`enum` / `match`、`Result` 错误处理。没有基础的话先过一遍 [The Rust Programming Language](https://doc.rust-lang.org/book/)。
- **C 与 Linux**：能读懂 C 代码，会用 `gcc`、`make`、`gdb` 和常用 shell 命令。
- **计算机组成**：了解寄存器、内存、栈和指令执行的基本概念。CS:APP 第 1–3 章会补齐。
- **硬件**：除 Lab 3.3 和 3.4 外只需要一台 Ubuntu 机器；这两个 lab 需要 NVIDIA GPU，可以用云端实例。

## 快速开始

阶段 1 的环境脚本会安装 RISC-V 交叉编译工具链和 QEMU，编译一个双文件样例并在 QEMU 中运行（预期退出码为 42）。

```bash
git clone https://github.com/YogzZ/toolchain-lab.git
cd toolchain-lab/stage1-riscv-linker
bash setup.sh
```

> [!NOTE]
> 脚本面向 Ubuntu，会调用 `sudo apt-get` 安装 `gcc-riscv64-linux-gnu`、`binutils-riscv64-linux-gnu` 和 `qemu-user`，并在当前目录生成 `add.c`、`main.c` 及编译产物。

跑通后从 [Lab 1.1](stage1-riscv-linker/lab1-asm.md) 开始。

## 仓库结构

```text
toolchain-lab/
├── stage1-riscv-linker/     # 阶段 1：RISC-V 汇编、ELF、静态 / 动态链接
│   ├── README.md            # 阶段概览与环境
│   ├── lab1-asm.md … lab5-abi.md
│   └── setup.sh             # 交叉编译 + QEMU 环境脚本
├── stage2-bril-opt/         # 阶段 2：Bril IR 上的优化器与 RISC-V 后端
├── stage3-gemm-opt/         # 阶段 3：CPU / GPU 矩阵乘法调优
├── stage4-toolchain-study/  # 阶段 4：wild / Cranelift / ThinLTO
└── notes/                   # 每个 lab 的笔记与思考题回答
```

## 后续方向

为了保持广度，课程不覆盖以下内容：语言前端（解析、类型检查）、LLVM 内部实现、调试信息与异常展开（DWARF、`.eh_frame`）、Mach-O 和 PE/COFF 格式，以及向量化、别名分析、PGO 等高级优化。选定方向后，可以从这里继续：

| 方向 | 课程里的基础 | 下一步 |
| --- | --- | --- |
| 链接器与二进制工具 | 1.2–1.5、4.1 | DWARF 与 `.eh_frame`、链接脚本、lld / mold / wild 源码与上游贡献 |
| 优化器 | 2.1–2.4、4.3 | 用 LLVM 新 pass manager [写 pass](https://llvm.org/docs/WritingAnLLVMNewPMPass.html)、别名分析与向量化、[Alive2](https://github.com/AliveToolkit/alive2) |
| 后端与代码生成 | 2.5、4.2 | LLVM TableGen 与 GlobalISel、指令调度、给 Cranelift 增加指令或优化 |
| ML 与 GPU 编译器 | 3.1–3.4 | MLIR dialect 开发、Triton 编译器源码、Tensor Core 代码生成 |
| 语言前端 | 无 | [*Crafting Interpreters*](https://craftinginterpreters.com/)、[rustc dev guide](https://rustc-dev-guide.rust-lang.org/) |

无论选择哪个方向，业界的认可主要来自公开的工作，例如上游项目的提交、技术博客和演讲。建议从阶段 4 开始向相关项目提交补丁。

## 综合参考资料

各 lab 的「准备」一节列出了分章节的材料，这里只放贯穿全程的书和课程。

- Randal E. Bryant, David R. O'Hallaron. [*Computer Systems: A Programmer's Perspective*](https://csapp.cs.cmu.edu/)（CS:APP）
- John R. Levine. *Linkers and Loaders*
- Keith D. Cooper, Linda Torczon. *Engineering a Compiler*
- Wen-mei W. Hwu, David B. Kirk, Izzat El Hajj. *Programming Massively Parallel Processors*（PMPP）
- [Cornell CS 6120: Advanced Compilers](https://www.cs.cornell.edu/courses/cs6120/2023fa/)（[自学版](https://www.cs.cornell.edu/courses/cs6120/2020fa/self-guided/)）
- [MaskRay 博客](https://maskray.me/)：链接器与工具链细节
- [Chris Fallin 博客](https://cfallin.org/blog/)：Cranelift 设计
