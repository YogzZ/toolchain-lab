# Lab 4.5 mlir：MLIR Dialect、Affine 变换与 C++ Pass 开发

这是课程的最后一个 lab。Lab 4.4 看到 Triton 底层正是基于 MLIR 构建的多层 IR。现在回到本地 CPU，直接复用阶段 3 构建好的 `llvm-project`，系统学习 MLIR 的多层 Dialect 体系：做完 Toy 教程体验多层渐进式 Lowering，用 `affine` pass 把高层循环变换与 Lab 4.2 的手工 CPU GEMM 优化一一对应，最后**亲手用 C++ 写一个 MLIR Rewrite Pattern / Pass 并用 `FileCheck` 验证通过**。

## 准备

### 必读

- [MLIR Toy 教程](https://mlir.llvm.org/docs/Tutorials/Toy/) 第 1–5 章
- [MLIR Affine dialect 文档](https://mlir.llvm.org/docs/Dialects/Affine/)
- [MLIR Pattern Rewriting](https://mlir.llvm.org/docs/PatternRewriter/)：`OpRewritePattern`、DRR 与贪心模式重写驱动
- [MLIR Pass Management](https://mlir.llvm.org/docs/PassManagement/)：`OperationPass` 定义与注册

### 选读

- [MLIR 语言参考](https://mlir.llvm.org/docs/LangRef/)：operation、region、block、attribute 与类型系统
- Lattner et al. 2021: *MLIR: Scaling Compiler Infrastructure for Domain Specific Computation*（CGO）：理解为什么需要多层可扩展 IR

### 自测

1. MLIR 里的 dialect、operation、region、block 分别是什么关系？
2. `affine.for` 和普通的 `scf.for` 相比加了什么限制，从而换来了哪些编译期循环分析能力？
3. `OpRewritePattern` 和 Dialect Conversion 的 `ConversionPattern` 各自用于解决什么任务？

## 开始

**无需租用 GPU 实例，也无需重编 LLVM**：在本地 CPU 机器上直接复用阶段 3 按步骤构建好的 `$LLVM_BUILD`（已启用 `-DLLVM_ENABLE_PROJECTS="...;mlir"` 与 `-DLLVM_BUILD_EXAMPLES=ON`）：

```bash
mlir-opt --version
toyc-ch5 --help
```

在 `stage4-gpu-ml-compiler/` 下新建 `mlir-pass/` 用于存放你的 Toy 测试输入与任务 3 的 C++ Pass 插件工程。

## 任务

### 任务 1：MLIR Toy 多层 Lowering 追踪 `中等`

跟着 Toy 教程完成第 1–5 章的示例编译运行，并用 `-emit=mlir`、`-emit=mlir-affine`、`-emit=mlir-llvm`（以及后续步骤）观察同一份张量程序是如何经由 `toy` → `affine` → `scf`/`arith`/`memref` → `llvm` dialect 逐层降级的。

### 任务 2：Affine 循环变换与手工 GEMM 对照 `中等`

写一个用 `affine` dialect（或通过 Toy 降级得到）表达的矩阵乘法 `.mlir`，用 `mlir-opt` 的 affine pass（如 `--affine-loop-tile`、`--affine-loop-unroll`、`--affine-data-copy-generate` 等）处理它，把生成的循环嵌套和内存副本结构与你在 Lab 4.2 手工做的 cache tiling、packing 逐一对应。

<details>
<summary>提示</summary>

- `mlir-opt --help | grep affine` 列出所有可用的 affine pass 及其参数（例如 `tile-sizes=...`、`fast-mem-space=...`）
- 注意观察 `--affine-data-copy-generate` 怎样把散落跨步的内存访问自动生成局部连续缓冲区拷贝——这正对应 Lab 4.2 的 packing 思想

</details>

### 任务 3：手写一个 C++ MLIR Rewrite Pass 并写 `FileCheck` 测试 `困难`

基于 `$LLVM_BUILD` 提供的 MLIR CMake 包，编写一个独立的 C++ MLIR Pass（或直接扩展 `toyc` / 编译成加载进 `mlir-opt --load-pass-plugin` 的共享库插件），利用 `mlir::OpRewritePattern` 实现一个真实的规范化或融合变换：

推荐实现（二选一或自行设计等价复杂度变换）：
- **选项 A（Toy Dialect 优化）**：在 Toy 或仿 Toy 方言上，除了教程自带的双重 `transpose(transpose(x))` 消除外，新增一条涉及控制/形状或算子融合的重写模式（例如 `add(matmul(A, B), C)` 融合为 `fused_matmul_add(A, B, C)`，或把 `reshape` 后的多余操作数化简折叠）
- **选项 B（标准 Dialect `arith`/`linalg`/`affine` 重写）**：写一个基于 `arith`/`linalg` 的 `OperationPass` + `applyPatternsGreedily`，识别并化简特定张量或标量计算模式（例如连续相同缩放合并、无用单位 `linalg`/转置化简或特定 `arith` 恒等式折叠）

编写至少 4 个 `.mlir` 测试用例（含正例与不能触发改写的反例），用 `mlir-opt ... | FileCheck` 验证通过。

<details>
<summary>提示</summary>

- 通过 `find_package(MLIR REQUIRED CONFIG)` 引入 `$LLVM_BUILD/lib/cmake/mlir`，写法与 Lab 3.3 的 LLVM out-of-tree 插件高度一致，可快速增量编译
- 使用 `mlir::PatternRewriter` 修改 IR 时务必用 `rewriter.replaceOpWithNewOp<...>()` 或 `rewriter.eraseOp()`，不要直接绕过 rewriter 修改图结构，否则贪心迭代驱动器不会重新触发依赖它的后续规则

</details>

## 测试

- Toy 第 1–5 章示例均能正常运行并输出各层 IR
- Affine 循环分块与数据拷贝变换结果清晰可验证
- 任务 3 的 C++ MLIR Pass 编译通过，且 4+ 个 `.mlir` 测试通过 `FileCheck`

## 思考题

**Question 1.** 结合任务 2 的实测输出：Lab 4.2 里手工做的五层循环分块、packing 和寄存器级 micro-kernel，哪些可以自然地在 `affine` dialect 里由 pass 表达，哪些目前很难直接表达或需要更低层的方言（如 `vector`/`llvm`）配合？

**Question 2.** 回顾阶段 3（LLVM IR）和本阶段（Triton / MLIR）：为什么说 LLVM IR「单一扁平抽象层」在面对高维张量算子和多种异构加速器时力不从心，而 MLIR 的多层 Dialect 架构恰好解决了什么本质问题？

## 完成清单

- [ ] Toy 1–5 章 lowering 路径与 Affine 变换对照表写入 `notes/lab4.5-mlir.md`
- [ ] 任务 3 的 C++ MLIR Pass 完成编译，全部 `FileCheck` 测试通过
- [ ] 两道思考题写入笔记
- [ ] 写完阶段总结，写入 `notes/stage4-report.md`
- [ ] 写完课程总结，写入 `notes/course-summary.md`
