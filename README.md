# toolchain-lab

一门从零构建并接轨工业界的编译器、链接器与异构算子编译实战课程。以 Rust 为主写自研工具链的主线，并在工业实战环节接入真实的 LLVM/MLIR（C++）、CUDA 与 Triton 生态。课程分 4 个阶段共 23 个 lab，覆盖 RISC-V 汇编与链接器、完整自研编译器（前端降级 → 中端优化 → 后端代码生成）、工业级通用工具链源码与动手改造，以及性能工程、GPU 与 ML 编译器。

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

这门课的目标是从浅到深建立编译与工具链领域完整的知识架构，并与业界工程实践直接接轨。一段程序从高级源码到在 CPU/GPU 硬件上高效运行，中间的每一层，你都会先亲手实现一遍教学规模的完整系统，再真正走进工业级仓库阅读源码、动手改代码并编写工业级测试。

lab 的选题全部对应业界的日常研发工作：

| 业界工作 | 对应 lab |
| --- | --- |
| 排查链接错误、符号冲突、重定位溢出 | 1.2、1.3 |
| 分析动态库加载和启动开销，配置 RELRO 等安全加固 | 1.4 |
| 维护 FFI 接口，处理库升级时的二进制兼容与异常展开 | 1.5 |
| 设计语言子集向 IR 的降级以及 `mem2reg` 栈变量提升 | 2.1、2.4 |
| 编写和调试标量、循环、别名及过程间优化 pass，评估收益 | 2.2–2.6 |
| 开发新目标指令选择、寄存器分配与随机差分测试 | 2.7、2.8 |
| 读懂并修改大型 Rust 工具链项目（链接器、ISLE 代码生成器） | 3.1、3.2 |
| 用 C++ 编写 LLVM NewPM 优化 Pass、TableGen/MIR 后端规则与 `FileCheck` 测试 | 3.3、3.4 |
| 调整 LTO 与 `codegen-units` 配置权衡编译时间与跨模块优化 | 3.5 |
| Roofline 性能建模、CPU/GPU 算子调优与编译器向量化诊断 | 4.1–4.3 |
| 用 Triton 与 MLIR（含 C++ Rewrite Pass）开发 ML/GPU 编译器 | 4.4、4.5 |

## Labs

### [阶段 1：RISC-V 与链接器](stage1-riscv-linker/README.md)

| Lab | 内容 | 产出 |
| --- | --- | --- |
| [1.1 asm](stage1-riscv-linker/lab1-asm.md) | RISC-V 汇编与调用约定 | 手写汇编 `fib`、链接前后指令对比 |
| [1.2 elf](stage1-riscv-linker/lab2-elf.md) | ELF 目标文件格式 | `rv-readelf` |
| [1.3 ld](stage1-riscv-linker/lab3-ld.md) | 静态链接 | `rv-ld` 迷你静态链接器 |
| [1.4 dyn](stage1-riscv-linker/lab4-dyn.md) | 动态链接与 linker relaxation | PLT/GOT 跟踪笔记、`rv-ld` relaxation |
| [1.5 abi](stage1-riscv-linker/lab5-abi.md) | ABI 分层 | 分层图、`cdylib` ABI 破坏实验 |

### [阶段 2：从零构建完整编译器](stage2-compiler/README.md)

| Lab | 内容 | 产出 |
| --- | --- | --- |
| [2.1 frontend](stage2-compiler/lab1-frontend.md) | 微型类 C 前端与 IR 降级 | `tinyc` 前端（输出 Bril `core` + `mem`） |
| [2.2 local](stage2-compiler/lab2-local.md) | CFG 与局部优化 | CFG、TDCE、带内存意识的 LVN |
| [2.3 dataflow](stage2-compiler/lab3-dataflow.md) | 数据流分析框架 | 通用 worklist 求解器与三个分析 |
| [2.4 ssa](stage2-compiler/lab4-ssa.md) | 支配树、`mem2reg` 与 SSA | 支配树、`mem2reg`、`to-ssa`、`from-ssa` |
| [2.5 loop](stage2-compiler/lab5-loop.md) | 循环优化、GVN 与 UB 语义 | LICM、GVN、Brench 报告 |
| [2.6 mem-ipo](stage2-compiler/lab6-mem-ipo.md) | 别名分析、内存优化与函数内联 | Basic AA、RLE/DSE、Call Graph 内联 |
| [2.7 isel](stage2-compiler/lab7-isel.md) | RISC-V 后端一：指令选择与全溢出 | `runtime/`、模式匹配指令选择、端到端测试 |
| [2.8 regalloc](stage2-compiler/lab8-regalloc.md) | RISC-V 后端二：寄存器分配与随机差分 | 线性扫描分配器、随机程序生成器与缩减器 |

### [阶段 3：工业级通用工具链与编译器](stage3-industrial-toolchain/README.md)

| Lab | 内容 | 产出 |
| --- | --- | --- |
| [3.1 wild](stage3-industrial-toolchain/lab1-wild.md) | `wild` 链接器 | 流水线图、`layout.rs` 笔记、小改动补丁 |
| [3.2 cranelift](stage3-industrial-toolchain/lab2-cranelift.md) | Cranelift 代码生成器 | 编译流程图、自定义 RISC-V ISLE 规则、后端对比 |
| [3.3 llvm-pass](stage3-industrial-toolchain/lab3-llvm-pass.md) | LLVM IR 与 NewPM Pass（C++） | out-of-tree 优化插件、`FileCheck`、Alive2 校验 |
| [3.4 llvm-backend](stage3-industrial-toolchain/lab4-llvm-backend.md) | LLVM 后端：TableGen 与 MIR | 三方后端对比、TableGen/MIR 小改动与测试 |
| [3.5 lto](stage3-industrial-toolchain/lab5-lto.md) | ThinLTO 全链路协同 | 三种 LTO 观测报告、跨 crate 内联证据 |

### [阶段 4：访存层次、GPU 算子与 ML 编译器](stage4-gpu-ml-compiler/README.md)

| Lab | 内容 | 产出 |
| --- | --- | --- |
| [4.1 roofline](stage4-gpu-ml-compiler/lab1-roofline.md) | 机器建模与朴素 GEMM | Roofline 图、6 种循环顺序对比 |
| [4.2 cpu](stage4-gpu-ml-compiler/lab2-cpu.md) | CPU GEMM 与优化诊断 | 分块、packing、SIMD、多线程与 LLVM remarks 分析 |
| [4.3 cuda](stage4-gpu-ml-compiler/lab3-cuda.md) | CUDA GEMM | 逐步优化的 kernel 与 `ncu` 分析 |
| [4.4 triton](stage4-gpu-ml-compiler/lab4-triton.md) | Triton GPU 编译器 | Triton GEMM、`TTIR→PTX` 追踪、算子融合分析 |
| [4.5 mlir](stage4-gpu-ml-compiler/lab5-mlir.md) | MLIR Dialect 与 C++ Pass | Toy lowering、Affine 对照、自定义 C++ MLIR Pass |

lab 之间紧密联动，建议按顺序完成：

- Lab 2.1 `tinyc` 编译出的带指针/数组类 C 程序，在 Lab 2.4 经 `mem2reg` 提升、在 Lab 2.6 经别名优化和内联、在 Lab 2.7/2.8 编译为 RISC-V 汇编后，直接交给 Lab 1.3/1.4 的 `rv-ld` 链接并在 QEMU 运行
- 阶段 3 趁热拿 `rv-ld` 和自研编译器对照 `wild`、`Cranelift` 与 `LLVM`，其中 Lab 3.2 用 Cranelift 与 LLVM 对比编译阶段 2 的 `bril-opt`
- 阶段 3 构建的本地 `llvm-project` 树同时支持 Lab 3.3、Lab 3.4 与阶段 4 的 Lab 4.5（MLIR），无需重复编译，更不会在租用 GPU 实例上耗费编译时间

## 怎么做一个 lab

每份讲义的结构相同：

1. **准备**：开工前要读的材料，分「必读」和「选读」，并给出几道自测题。如果自测题答不上来，先回到材料，再开始写代码。
2. **开始**：环境、目录和起步命令。
3. **任务**：需要写代码或做实验的部分。每个任务标有难度：
   - `简单`：照着提示几十分钟到一两小时能完成
   - `中等`：需要先想清楚设计，通常要调试
   - `困难`：涉及较多边界情况，或需要改动大型代码库
4. **提示**：每个任务下面的折叠列表。先自己试，卡住了再看。
5. **测试**：判断任务是否完成的具体命令、测试套件（含 `FileCheck` / Brench / 差分测试）或性能指标。
6. **思考题**：用文字回答，写进这个 lab 的笔记。
7. **挑战**：可选的加深任务，不影响完成判定。
8. **完成清单**：全部勾选即视为完成这个 lab。

代码放在对应阶段目录下（例如 `stage1-riscv-linker/rv-ld/`），笔记放在 [`notes/`](notes/)，模板见 [`notes/README.md`](notes/README.md)。

## 先修要求

- **Rust**：能独立写几百到上千行的命令行程序，熟悉所有权、`enum` / `match`、`Result` 错误处理。没有基础的话先过一遍 [The Rust Programming Language](https://doc.rust-lang.org/book/)。
- **C 与现代 C++ / CMake**：能读懂 C 代码，会用 `gcc`、`make`、`gdb`；能编写并编译基础 C++17 类与 CMake 工程（用于阶段 3 的 LLVM Pass/后端与阶段 4 的 MLIR Pass）。
- **计算机组成**：了解寄存器、内存、栈和指令执行的基本概念。CS:APP 第 1–3 章会补齐。
- **硬件**：23 个 lab 中**只有 Lab 4.3 和 4.4 需要 NVIDIA GPU**（可按小时租用云端实例集中完成）；其余全部 21 个 lab（包括 LLVM 与 MLIR 源码开发）均可在本地 Ubuntu CPU 机器上完成。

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
├── stage1-riscv-linker/          # 阶段 1：RISC-V 汇编、ELF、静态/动态链接与 ABI
│   ├── README.md
│   ├── lab1-asm.md … lab5-abi.md
│   └── setup.sh
├── stage2-compiler/              # 阶段 2：tinyc 前端、中端优化器与 RISC-V 后端
│   ├── README.md
│   └── lab1-frontend.md … lab8-regalloc.md
├── stage3-industrial-toolchain/  # 阶段 3：wild、Cranelift、LLVM Pass/后端与 ThinLTO
│   ├── README.md
│   └── lab1-wild.md … lab5-lto.md
├── stage4-gpu-ml-compiler/       # 阶段 4：Roofline、CPU/CUDA GEMM、Triton 与 MLIR
│   ├── README.md
│   └── lab1-roofline.md … lab5-mlir.md
└── notes/                        # 每个 lab 的笔记、思考题与阶段总结
```

## 后续方向

本课程已经覆盖了极简语言降级、`mem2reg`、基础别名分析、函数内联、LLVM NewPM / TableGen / MIR 实战及 MLIR Rewrite Pass。在此之上，若想在某一具体方向继续冲击核心研发或社区维护者水平，可以从以下方向深入：

| 方向 | 课程里的基础 | 下一步 |
| --- | --- | --- |
| 链接器与二进制工具 | 1.2–1.5、3.1 | 完整 DWARF 与 `.eh_frame` 展开引擎、链接脚本、Mach-O / PE-COFF、向 `wild` / `lld` / `mold` 提交上游 PR |
| 中端优化与程序分析 | 2.2–2.6、3.3、3.5 | 指针与过程间全程序分析（Andersen/SVF）、MemorySSA、自动向量化（SLP/LV）、PGO 与链接后优化（BOLT） |
| 后端与代码生成 | 2.7–2.8、3.2、3.4 | GlobalISel 全局指令选择、指令调度与软件流水线、图着色与复杂寄存器合并、给 Cranelift / LLVM 贡献指令与优化规则 |
| ML 与 GPU 编译器 | 4.1–4.5 | 自定义 MLIR Dialect Conversion、多面体（Polyhedral）调度、Triton 编译器源码修改、Tensor Core / CUTLASS 代码生成 |
| 语言前端与类型系统 | 2.1 | 类型推断（Hindley–Milner）、泛型单态化与所有权/借用检查、[*Crafting Interpreters*](https://craftinginterpreters.com/)、[rustc dev guide](https://rustc-dev-guide.rust-lang.org/) |

业界的认可主要来自公开的技术成果。建议在完成阶段 3 后，直接基于在 `wild`、`Cranelift`、`LLVM` 或 `MLIR` 中的实验补丁尝试向开源社区提交 PR。

## 综合参考资料

各 lab 的「准备」一节列出了分章节的材料，这里放贯穿全程的核心书籍、课程与手册：

- Randal E. Bryant, David R. O'Hallaron. [*Computer Systems: A Programmer's Perspective*](https://csapp.cs.cmu.edu/)（CS:APP）
- John R. Levine. *Linkers and Loaders*
- Keith D. Cooper, Linda Torczon. *Engineering a Compiler*
- Wen-mei W. Hwu, David B. Kirk, Izzat El Hajj. *Programming Massively Parallel Processors*（PMPP）
- [Cornell CS 6120: Advanced Compilers](https://www.cs.cornell.edu/courses/cs6120/2023fa/)（[自学版](https://www.cs.cornell.edu/courses/cs6120/2020fa/self-guided/)）
- [LLVM Language Reference Manual](https://llvm.org/docs/LangRef.html) 与 [MLIR 文档](https://mlir.llvm.org/docs/)
- [Alive2](https://github.com/AliveToolkit/alive2)：LLVM IR 自动精化验证工具
- [MaskRay 博客](https://maskray.me/)：链接器与工具链细节
- [Chris Fallin 博客](https://cfallin.org/blog/)：Cranelift 与工业级后端设计
