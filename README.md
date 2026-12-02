# 编译器、链接器与 GPU 算子：48 周底层学习计划（Rust 向）

> 节奏：每周 10 小时（周二/四晚各 1.5h 理论，周六上午 4h 实战，周日下午 3h 复盘）

## 阶段一：硬件心智、RISC-V 与链接器底层（第 1–12 周）
- [ ] **第 1–3 周：** CS:APP 第 3、6 章；RISC-V 汇编与 ELF psABI 调用约定；Ubuntu 跑通交叉编译与 `qemu-riscv64`
- [ ] **第 4–6 周：** CS:APP 第 7 章；Rust 手写迷你 `readelf`；参考 `ksco/rvld` 用 Rust 实现极简 RISC-V 静态链接器
- [ ] **第 7–9 周：** 动态链接（PIC/GOT/PLT）与 RISC-V Linker Relaxation（MaskRay 博客 + Ian Lance Taylor 系列）
- [ ] **第 10–12 周：** Swift Library Evolution 文档；结合 `ai-ledger.md` 画出 ELF 动态链接层 vs 语言运行时 ABI 分层图

## 阶段二：中端 IR 与标量优化（第 13–24 周）
- [ ] **第 13–15 周：** Cornell CS 6120 + Bril IR；Rust 实现 CFG、TDCE、LVN
- [ ] **第 16–18 周：** Rust 实现通用 Worklist 数据流分析框架（Liveness / Reaching Definitions）
- [ ] **第 19–21 周：** 支配树、支配边界、`to-SSA` 与 `from-SSA`
- [ ] **第 22–24 周：** 在 SSA 上实现 LICM 与 GVN，跑基准测试对比指令数

## 阶段三：访存层次、循环变换与 GPU 算子底座（第 25–36 周）
- [ ] **第 25–30 周：** Roofline 模型；纯 Rust 优化 CPU 矩阵乘法（循环换序 -> Cache Tiling -> SIMD -> 多线程）
- [ ] **第 31–36 周：** PMPP 前 10 章 + Simon Boehm CUDA Matmul + Triton 教程 + MLIR Toy 前 5 章；云端 GPU 复现 GEMM 调优

## 阶段四：全程序协同与 Rust 工业级源码深潜（第 37–48 周）
- [ ] **第 37–42 周：** 研读 `davidlattimore/wild` 链接器源码与 `DESIGN.md`（重点看 `layout.rs` 与并行化）
- [ ] **第 43–48 周：** 研读 `Cranelift`（E-graphs / ISLE / `regalloc2` / `riscv64`）；用 `rustc` 观测 ThinLTO 全链路联动
