# 阶段 3：工业级通用工具链与编译器

刚在阶段 1 和阶段 2 写完教学规模的链接器和完整编译器，趁着对链接、SSA、别名分析、指令选择与寄存器分配记忆最新鲜，这个阶段直接切入工业级通用工具链：[wild](https://github.com/davidlattimore/wild) 链接器、[Cranelift](https://github.com/bytecodealliance/wasmtime/tree/main/cranelift) 代码生成器、**LLVM（NewPM Pass + RISC-V 后端）**以及 `rustc` ThinLTO。

这个阶段不只是读代码写笔记，而是要求**真正走进工业代码库动手改动并跑通测试**：给 `wild` 加诊断统计、给 Cranelift 加一条 RISC-V ISLE 规则、用 C++ 写一个带别名分析与 `FileCheck` 测试的 LLVM NewPM Pass、在 LLVM RISC-V 后端做一次 TableGen/MIR 改动。

## Labs

| Lab | 内容 | 产出 |
| --- | --- | --- |
| [3.1 wild](lab1-wild.md) | `wild` 链接器 | 流水线图、`layout.rs` 阅读笔记、小改动补丁 |
| [3.2 cranelift](lab2-cranelift.md) | Cranelift 代码生成器 | 编译流程图、自定义 RISC-V ISLE 规则与测试、后端对比 |
| [3.3 llvm-pass](lab3-llvm-pass.md) | LLVM IR 与 NewPM Pass（C++） | out-of-tree 优化 Pass 插件、`FileCheck` 测试、Alive2 校验 |
| [3.4 llvm-backend](lab4-llvm-backend.md) | LLVM 后端：TableGen 与 MIR | 三方后端对比、TableGen/MIR 小改动与回归测试 |
| [3.5 lto](lab5-lto.md) | ThinLTO 全链路协同 | 三种 LTO 模式观测报告、跨 crate 内联证据 |

## 读源码与改代码的方法

- **先跑起来**：编译、跑通官方测试套件、用它处理真实项目
- **带着问题读**：每个任务都列出了核心问题，在笔记中回答并标明具体源码路径与符号名
- **用工具验证**：借助日志（`RUST_LOG=trace`）、`llvm-tblgen`、`llc -print-after-all` 或调试器验证理解，不要干看代码
- **先对比、再小改**：对照阶段 1 的 `rv-ld` 和阶段 2 的 `bril-opt` 找出设计差距，然后动手实现一个小特性或优化规则，并用对应项目的测试框架（`cargo test` / `FileCheck`）验收

## 统一构建 `llvm-project`（供 Lab 3.3、3.4 与阶段 4 Lab 4.5 共用）

Lab 3.3、Lab 3.4 以及阶段 4 的 Lab 4.5（MLIR）共用同一份本地构建的 `llvm-project`——**只编译一次，全程在本地 CPU 机器完成**（不要在按小时计费的 GPU 实例上编译 LLVM）。建议放在独立目录（如 `~/workspace/llvm-project`）：

```bash
git clone --depth 1 https://github.com/llvm/llvm-project.git
cd llvm-project
cmake -G Ninja -S llvm -B build \
  -DCMAKE_BUILD_TYPE=RelWithDebInfo \
  -DLLVM_ENABLE_ASSERTIONS=ON \
  -DLLVM_ENABLE_PROJECTS="clang;lld;mlir" \
  -DLLVM_BUILD_EXAMPLES=ON \
  -DLLVM_TARGETS_TO_BUILD="RISCV;host" \
  -DLLVM_USE_LINKER=lld \
  -DLLVM_PARALLEL_LINK_JOBS=2
cmake --build build -- opt llc llvm-tblgen FileCheck lli mlir-opt toyc-ch5
```

> [!TIP]
> 链接 LLVM/MLIR 非常吃内存。务必使用 `-DLLVM_USE_LINKER=lld`（先 `sudo apt-get install -y lld ninja-build cmake`）并限制 `-DLLVM_PARALLEL_LINK_JOBS=2`（或 `1`），否则 16 GB 内存机器用默认 GNU `ld` 并行链接极易 OOM。若你的机器内存充足且需要完整测试工具，也可直接 `cmake --build build` 全量编译所需二进制。

后续配置环境变量方便各 lab 复用：

```bash
export LLVM_BUILD=~/workspace/llvm-project/build
export PATH="$LLVM_BUILD/bin:$PATH"
```

## 阶段总结

做完 5 个 lab 后写一篇 1500–2000 字左右的总结，放在 `notes/stage3-summary.md`：以「链接器（`rv-ld` vs `wild`）」「中端优化（`bril-opt` vs Cranelift e-graph vs LLVM NewPM）」「后端生成（自研 RISC-V 后端 vs Cranelift ISLE/`regalloc2` vs LLVM SelectionDAG/TableGen/`RegAllocGreedy`）」「编译与链接协同（ThinLTO）」四条主线，总结教学实现与工业级工具链的核心差异。
