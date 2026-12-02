# Lab 2.4 ssa：支配树、`mem2reg` 与 SSA

这个 lab 计算支配关系，然后实现现代编译器的关键入口变换 `mem2reg`（把 Lab 2.1 前端降级出的栈槽变量提升回 SSA 寄存器），并实现通用的 `to-ssa` 和 `from-ssa`。Lab 2.5 的 GVN/LICM、Lab 2.6 的别名与内联以及阶段 3 的 LLVM IR / Cranelift CLIF 都建立在 SSA 之上。

## 准备

### 必读

- CS 6120 [Lesson 5: Global Analysis](https://www.cs.cornell.edu/courses/cs6120/2023fa/lesson/5/)：支配、支配树、支配边界
- CS 6120 [Lesson 6: Static Single Assignment](https://www.cs.cornell.edu/courses/cs6120/2023fa/lesson/6/)
- Cooper, Harvey, Kennedy: [A Simple, Fast Dominance Algorithm](https://www.cs.tufts.edu/comp/150FP/archive/keith-cooper/dom14.pdf)
- Bril 文档中的 SSA 扩展说明：Bril 的 SSA 表示形式（`phi` 指令）以你使用的 Bril 版本文档为准

### 选读

- Cytron et al. 1991: *Efficiently Computing Static Single Assignment Form and the Control Dependence Graph*：φ 插入和重命名算法的原始论文
- Briggs, Cooper, Harvey, Simpson 1998: *Practical Improvements to the Construction and Destruction of Static Single Assignment Form*：lost-copy 和 swap 问题

### 自测

1. 「A 支配 B」的定义是什么？立即支配者为什么唯一？
2. 支配边界和 φ 节点的位置有什么关系？
3. 为什么并非所有 `alloc` 都能被 `mem2reg` 提升？指针逃逸了会怎样？

## 开始

在 `bril-opt` 中新建 `dom` 和 `ssa` 模块，并加上 `--pass mem2reg`、`--pass to-ssa`、`--pass from-ssa`。

## 任务

### 任务 1：支配关系 `中等`

计算支配集合、立即支配者、支配树和支配边界。先写朴素的迭代算法，再实现 Cooper–Harvey–Kennedy 算法，用前者校验后者。

<details>
<summary>提示</summary>

- 朴素算法：`dom(n) = {n} ∪ ⋂ dom(p)`，对所有前驱 `p` 取交集，迭代到不动点
- CHK 算法依赖逆后序编号，`intersect` 函数沿立即支配者链往上走
- 不可达块会让两种算法都出问题，先把它们删掉
- 用基于性质的测试（property-based testing，例如 `proptest` crate）在随机生成的 CFG 上比较两种实现

</details>

### 任务 2：`mem2reg`（栈变量提升为 SSA）`中等`

识别函数内可提升的局部栈槽（`alloc 1`），用支配边界插入 φ 节点并重命名，直接把对栈槽的 `load`/`store` 替换成 SSA 寄存器传值，并删掉已无用的 `alloc` 和 `free`。

<details>
<summary>提示</summary>

- 判定一个 `p = alloc n` 是否可提升（promotable）：1) `n` 必须是编译期已知常量 `1`；2) `p`（以及它的任意 `id` 别名）**仅**用作 `load p`、`store p val` 的地址参数，或者仅用于最终 `free p`；一旦 `p` 被传给 `call`、`ret`、`ptradd`，或者被作为值 `store` 进另一块内存，就视为「逃逸」，不可提升
- 把每个可提升的 `p` 当作一个虚拟变量：`store p v` 视作定值点，`load p` 视作使用点
- 沿支配树做重命名后，把 `load` 的目的变量改写（或发一条 `id` 复制）为当前到达的值，删除原本的 `store`、`load`、`alloc` 和只用于释放该槽的 `free`
- 对 Lab 2.1 `tinyc` 生成的 Bril 程序跑 `--pass mem2reg`，统计动态指令数和内存读写次数的降幅

</details>

### 任务 3：`to-ssa` `困难`

对任意非 SSA 的 Bril 程序，在支配边界插入 φ 节点，然后沿支配树重命名变量。

<details>
<summary>提示</summary>

- 对每个变量，从它的定值块出发，在迭代支配边界上插入 φ。插入的 φ 本身也是定值
- 重命名时为每个变量维护一个栈：进入块时压入新名字，离开块时弹出
- 处理后继块的 φ 参数时，用当前栈顶的名字。某条路径上变量未定义的情况要单独标记
- 函数参数视作入口块的定值

</details>

### 任务 4：`from-ssa` `中等`

把 φ 节点替换为前驱块末尾的复制指令，使程序回到常规低级 Bril 形式以便后端代码生成。

<details>
<summary>提示</summary>

- 先拆分关键边：前驱有多个后继、且后继有多个前驱的边，中间插入一个新块
- 同一个块里的多个 φ 是并行赋值的，按顺序生成复制会出错。生成复制时检查依赖，必要时引入临时变量

</details>

## 测试

- 全部 `benchmarks/core` 经过 `to-ssa | from-ssa` 往返后结果正确
- Lab 2.1 的全部 `tinyc` 程序经过 `mem2reg`（再配合 `tdce`）后结果与原程序一致，且原来由局部变量产生的 `alloc`/`load`/`store` 全部消失
- 用 Bril 仓库 `examples/` 中的 SSA 检查脚本确认 `mem2reg` 和 `to-ssa` 输出满足每个变量只被静态赋值一次

## 思考题

**Question 1.** 最小 SSA、剪枝 SSA（pruned SSA）和半剪枝 SSA 有什么区别？你的 `mem2reg` / `to-ssa` 属于哪一种？

**Question 2.** 举一个例子，说明 `from-ssa` 直接按顺序插入复制会出错（lost-copy 或 swap 问题）。

## 完成清单

- [ ] 两种支配算法在随机 CFG 上结果一致
- [ ] `tinyc` 测试程序经 `mem2reg` 后栈槽内存读写被消除且运行正确
- [ ] 全部 `benchmarks/core` 经过 `to-ssa | from-ssa` 往返通过并满足 SSA 检查
- [ ] 两道思考题写入 `notes/lab2.4-ssa.md`
