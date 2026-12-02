# toolchain-lab

用 Rust 系统学习编译器、链接器与 GPU 算子的 48 周计划，从 RISC-V 汇编和 ELF 一路做到读工业级链接器和代码生成器的源码。

![Rust](https://img.shields.io/badge/lang-Rust-orange?logo=rust)
![RISC-V](https://img.shields.io/badge/target-RISC--V-blue)
![Platform](https://img.shields.io/badge/platform-Ubuntu-E95420?logo=ubuntu)

## 目录

- [路线概览](#路线概览)
- [快速开始](#快速开始)
- [仓库结构](#仓库结构)
- [学习节奏](#学习节奏)
- [详细路线图](#详细路线图)
- [参考资料](#参考资料)

## 路线概览

| 阶段 | 周次 | 主题 | 产出目录 |
| --- | --- | --- | --- |
| 一 | 1–12 | 硬件心智、RISC-V 与链接器底层 | [`stage1-riscv-linker/`](stage1-riscv-linker/) |
| 二 | 13–24 | 中端 IR 与标量优化 | [`stage2-bril-opt/`](stage2-bril-opt/) |
| 三 | 25–36 | 访存层次、循环变换与 GPU 算子 | [`stage3-gemm-opt/`](stage3-gemm-opt/) |
| 四 | 37–48 | 全程序协同与 Rust 工业级源码 | [`stage4-toolchain-study/`](stage4-toolchain-study/) |

## 快速开始

第 1 周的环境脚本会安装 RISC-V 交叉编译工具链和 QEMU，编译一个双文件样例并在 QEMU 中运行（预期退出码为 42）。

```bash
git clone https://github.com/YogzZ/toolchain-lab.git
cd toolchain-lab/stage1-riscv-linker
bash week1-setup.sh
```

> [!NOTE]
> 脚本面向 Ubuntu，会调用 `sudo apt-get` 安装 `gcc-riscv64-linux-gnu`、`binutils-riscv64-linux-gnu` 和 `qemu-user`，并在当前目录生成 `add.c`、`main.c` 及编译产物。

运行后可以用这些命令观察链接前后的变化：

```bash
riscv64-linux-gnu-readelf -r main.o                          # 重定位条目
riscv64-linux-gnu-objdump -d main.o                          # 链接前反汇编
riscv64-linux-gnu-objdump -d demo.elf | grep -A 25 '<main>:' # 链接后反汇编
```

## 仓库结构

```text
toolchain-lab/
├── stage1-riscv-linker/     # 阶段一：ELF 工具、迷你静态链接器
│   └── week1-setup.sh       # 交叉编译 + QEMU 环境脚本
├── stage2-bril-opt/         # 阶段二：Bril IR 上的数据流分析与 SSA 优化
├── stage3-gemm-opt/         # 阶段三：CPU / GPU 矩阵乘法调优
├── stage4-toolchain-study/  # 阶段四：wild / Cranelift 源码阅读笔记
└── notes/                   # 每周复盘笔记
```

## 学习节奏

每周 10 小时：

| 时间 | 时长 | 内容 |
| --- | --- | --- |
| 周二、周四晚 | 各 1.5h | 理论 |
| 周六上午 | 4h | 实战 |
| 周日下午 | 3h | 复盘 |

## 详细路线图

### 阶段一：硬件心智、RISC-V 与链接器底层（第 1–12 周）

- [ ] **第 1–3 周：** CS:APP 第 3、6 章；RISC-V 汇编与 ELF psABI 调用约定；Ubuntu 跑通交叉编译与 `qemu-riscv64`
- [ ] **第 4–6 周：** CS:APP 第 7 章；Rust 手写迷你 `readelf`；参考 `ksco/rvld` 用 Rust 实现极简 RISC-V 静态链接器
- [ ] **第 7–9 周：** 动态链接（PIC/GOT/PLT）与 RISC-V Linker Relaxation（MaskRay 博客 + Ian Lance Taylor 系列）
- [ ] **第 10–12 周：** Swift Library Evolution 文档；画出 ELF 动态链接层 vs 语言运行时 ABI 分层图

### 阶段二：中端 IR 与标量优化（第 13–24 周）

- [ ] **第 13–15 周：** Cornell CS 6120 + Bril IR；Rust 实现 CFG、TDCE、LVN
- [ ] **第 16–18 周：** Rust 实现通用 Worklist 数据流分析框架（Liveness / Reaching Definitions）
- [ ] **第 19–21 周：** 支配树、支配边界、`to-SSA` 与 `from-SSA`
- [ ] **第 22–24 周：** 在 SSA 上实现 LICM 与 GVN，跑基准测试对比指令数

### 阶段三：访存层次、循环变换与 GPU 算子底座（第 25–36 周）

- [ ] **第 25–30 周：** Roofline 模型；纯 Rust 优化 CPU 矩阵乘法（循环换序 → Cache Tiling → SIMD → 多线程）
- [ ] **第 31–36 周：** PMPP 前 10 章 + Simon Boehm CUDA Matmul + Triton 教程 + MLIR Toy 前 5 章；云端 GPU 复现 GEMM 调优

### 阶段四：全程序协同与 Rust 工业级源码深潜（第 37–48 周）

- [ ] **第 37–42 周：** 研读 `davidlattimore/wild` 链接器源码与 `DESIGN.md`（重点看 `layout.rs` 与并行化）
- [ ] **第 43–48 周：** 研读 `Cranelift`（E-graphs / ISLE / `regalloc2` / `riscv64`）；用 `rustc` 观测 ThinLTO 全链路联动

## 参考资料

**阶段一**
- [CS:APP](https://csapp.cs.cmu.edu/)（第 3、6、7 章）
- [RISC-V ELF psABI](https://github.com/riscv-non-isa/riscv-elf-psabi-doc)
- [ksco/rvld](https://github.com/ksco/rvld)
- [MaskRay 博客](https://maskray.me/)
- [Ian Lance Taylor: Linkers 系列](https://www.airs.com/blog/archives/38)
- [Swift Library Evolution](https://github.com/swiftlang/swift/blob/main/docs/LibraryEvolution.rst)

**阶段二**
- [Cornell CS 6120](https://www.cs.cornell.edu/courses/cs6120/)
- [Bril](https://github.com/sampsyo/bril)

**阶段三**
- *Programming Massively Parallel Processors*（PMPP）
- [Simon Boehm: How to Optimize a CUDA Matmul Kernel](https://siboehm.com/articles/22/CUDA-MMM)
- [Triton 教程](https://triton-lang.org/main/getting-started/tutorials/index.html)
- [MLIR Toy 教程](https://mlir.llvm.org/docs/Tutorials/Toy/)

**阶段四**
- [davidlattimore/wild](https://github.com/davidlattimore/wild)
- [Cranelift](https://github.com/bytecodealliance/wasmtime/tree/main/cranelift)
- [regalloc2](https://github.com/bytecodealliance/regalloc2)
