# Lab 3.3 llvm-pass：LLVM IR 与 NewPM 优化 Pass 开发

阶段 2 用 Rust 在 Bril 上手写了一整套中端优化。从这个 lab 开始接轨工业界最通用的 C++ 编译器基础设施 LLVM：搭建一个 out-of-tree CMake `PassPlugin`，用 LLVM New Pass Manager（NewPM）API 获取 `DominatorTree`、`LoopInfo` 与 `AAResults`，实现一个有实际优化效果且经得起 `FileCheck` 与 Alive2 精化语义检验的中端 Pass。

## 准备

### 必读

- [LLVM Language Reference](https://llvm.org/docs/LangRef.html)：SSA、`alloca`、`getelementptr`、`undef` 与 `poison`、`nsw`/`nuw`/`exact` 标记
- [Writing an LLVM Pass (New PM)](https://llvm.org/docs/WritingAnLLVMNewPMPass.html)：NewPM 插件结构与 `PreservedAnalyses`
- [LLVM Programmer's Manual](https://llvm.org/docs/ProgrammersManual.html)：`isa`/`dyn_cast`、`SmallVector`、`DenseMap`、遍历 IR 的惯用法
- [FileCheck 文档](https://llvm.org/docs/CommandGuide/FileCheck.html)：`CHECK`、`CHECK-NEXT`、`CHECK-LABEL`、`CHECK-NOT`

### 选读

- [LLVM AliasAnalysis 文档](https://llvm.org/docs/AliasAnalysis.html)：工业级 `AAResults` 与 `ModRefInfo` 接口
- [Alive2](https://github.com/AliveToolkit/alive2) 与 [Alive2 在线验证](https://alive2.llvm.org/ce/)：用 SMT 求解器自动验证 LLVM IR 变换是否引入 UB

### 自测

1. NewPM 中的 `PreservedAnalyses::all()` 和 `PreservedAnalyses::none()` 分别起什么作用？乱写会导致什么后果？
2. LLVM IR 中 `poison` 值和 `undef` 值有什么区别？为什么 `add nsw` 溢出产生的是 `poison` 而不是立即触发 UB？
3. 在 LLVM IR 里，一个在 C 源码里写出的指针算术 `p + i` 会被表示成什么指令？

## 开始

先确认你已按本阶段 README 的步骤构建好共用的 `llvm-project`（并导出 `LLVM_BUILD` 与 `PATH`）。在 `stage3-industrial-toolchain/` 下新建独立工程 `llvm-pass-plugin/`：

```bash
cd stage3-industrial-toolchain
mkdir -p llvm-pass-plugin && cd llvm-pass-plugin
```

用 `find_package(LLVM REQUIRED CONFIG)` 编写 `CMakeLists.txt` 链接到 `$LLVM_BUILD/lib/cmake/llvm`，通过 `opt -load-pass-plugin=./libMyPass.so -passes="..."` 运行，不改动 `llvm-project` 源码即可秒级增量编译。

## 任务

### 任务 1：搭建 out-of-tree NewPM PassPlugin `简单`

跑通最小 `PassPluginLibraryInfo` 骨架：注册一个 Function Pass，遍历函数内所有基本块和指令并打印统计信息，确认 `opt -load-pass-plugin` 可以成功加载运行。

<details>
<summary>提示</summary>

- 参考 LLVM 官方树内 `HelloWorld` 与 `Bye` 示例的 `getPassPluginInfo` 注册宏
- 留意编译插件时使用的 C++ 标准（如 C++17）和 RTTI 选项（通常 `-fno-rtti` 若构建的 LLVM 关闭了 RTTI）必须与 `llvm-config --cxxflags` 一致

</details>

### 任务 2：实现一个带分析依赖的优化 Pass `困难`

基于 `FunctionAnalysisManager` 实现一个真实有效的优化 Pass（推荐下面二选一，或实现完整版）：

- **选项 A（内存/循环方向）**：利用 `LoopInfo`、`DominatorTree` 与 `AAResults` 实现一个轻量「带别名验证的循环不变加载外提」或「块内冗余加载消除（RLE）」，对照你在 Lab 2.6 在 Bril 上手写的版本
- **选项 B（标量/代数方向）**：利用 `DominatorTree`、`ValueTracking`（或手工规则）和 `IRBuilder` 实现一个结合 `nsw`/`nuw`/`exact` 标志的算术化简与强度削弱 Pass（如 `(x + C1) + C2` 合并、安全前提下的 `mul` 转 `shl`、`udiv` 2 的幂转 `lshr` 等），注意正确传递或剥离溢出标志以免触发 `poison` 错误

<details>
<summary>提示</summary>

- 修改 IR 时使用 `llvm::IRBuilder<>` 在目标指令前插入新指令，再用 `replaceAllUsesWith()` 替换并延迟 `eraseFromParent()`（切勿边用 range-for 遍历边直接删除指令，可使用 `llvm::make_early_inc_range`）
- 如果改了指令但没修改 CFG 结构，返回 `PreservedAnalyses::none()` 之前至少可保留 `CFGAnalyses`（`PA.preserveSet<CFGAnalyses>()`）；若只改动算术指令没增删块，思考它还保留了 `DominatorTreeAnalysis` 和 `LoopAnalysis` 吗？
- 用 `clang -O1 -Xclang -disable-llvm-passes -emit-llvm -S foo.c -o foo.ll` 生成接近真实世界的输入，再先过一遍 `opt -passes=mem2reg` 喂给你的 Pass

</details>

### 任务 3：编写 `opt` + `FileCheck` 测试套件 `中等`

编写至少 6 个 `.ll` 测试文件（模仿 `llvm/test/Transforms/` 的格式），用命令行注释 `RUN: opt -load-pass-plugin=... -passes=... -S %s | FileCheck %s` 配合 `CHECK` / `CHECK-NOT` 检验：
- 至少 3 个应该成功触发优化的正例
- 至少 3 个因为别名不确定（`MayAlias`）、内存写/函数调用阻断或 UB/溢出标志风险而**必须拒绝优化**的反例

<details>
<summary>提示</summary>

- 为测试文件写个简单脚本或 CTest 目标一键跑完所有 `FileCheck`
- 使用 `FileCheck` 的 `[[VAR:%.*]]` 捕获正则匹配 SSA 变量名，不要把 `%1`、`%2` 写死

</details>

### 任务 4：Alive2 精化语义校验 `简单`

挑出你 Pass 做的 2–3 个典型变换（特别是涉及 `nsw`/`nuw`、有符号除移位或条件分支的变换），放进 Alive2（在线版 `alive2.llvm.org/ce/` 或本地编译版）校验它们在 `undef`/`poison`/边界值（如 `INT_MIN`）下是否严格合法。把至少一次验证结果（或发现的边界反例与修复过程）写进笔记。

## 测试

- 全部 6+ 个 `.ll` 用例通过 `FileCheck`
- 对一个含循环和指针运算的真实 C 程序，对比跑你的 Pass 前后 IR，并分别编译成可执行文件确认运行结果一致

## 思考题

**Question 1.** 相比你在阶段 2 `bril-opt` 里手动调度 pass、每次自己决定何时重算 CFG/DominatorTree，LLVM NewPM 的 `AnalysisManager` 与 `PreservedAnalyses` 机制解决了什么核心工程问题？

**Question 2.** 用一个具体例子（例如把 `x * 2 / 2` 化简成 `x`，或保留了 `nsw` 标志后做重结合），说明忽略 `poison` 语义如何导致编译器产生错误优化，以及 Alive2 是怎么帮你抓到它的。

## 完成清单

- [ ] out-of-tree NewPM `PassPlugin` 编译并可被 `opt` 加载执行
- [ ] 实现带 `DominatorTree`/`LoopInfo`/`AAResults` 的优化 Pass，且正确维护 `PreservedAnalyses`
- [ ] 至少 6 个 `.ll` 用例通过 `FileCheck` 测试（含正例与反例）
- [ ] Alive2 校验记录与两道思考题写入 `notes/lab3.3-llvm-pass.md`
