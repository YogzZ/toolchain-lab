# Lab 2.3 ssa：支配树与 SSA

上一个：[Lab 2.2 dataflow](lab2-dataflow.md) · [阶段 2](README.md) · 下一个：[Lab 2.4 loop](lab4-loop.md)

这个 lab 计算支配关系，然后把程序转换成 SSA 形式再转回来。Lab 2.4 的 GVN 建立在 SSA 上，Cranelift 等工业编译器的 IR 也采用 SSA 形式。

## 准备

### 必读

- CS 6120 [Lesson 5: Global Analysis](https://www.cs.cornell.edu/courses/cs6120/2023fa/lesson/5/)：支配、支配树、支配边界
- CS 6120 [Lesson 6: Static Single Assignment](https://www.cs.cornell.edu/courses/cs6120/2023fa/lesson/6/)
- Cooper, Harvey, Kennedy: [A Simple, Fast Dominance Algorithm](https://www.cs.tufts.edu/comp/150FP/archive/keith-cooper/dom14.pdf)
- Bril 文档中的 SSA 扩展说明：Bril 的 SSA 表示形式以你使用的 Bril 版本文档为准

### 选读

- Cytron et al. 1991: *Efficiently Computing Static Single Assignment Form and the Control Dependence Graph*：φ 插入和重命名算法的原始论文
- Briggs, Cooper, Harvey, Simpson 1998: *Practical Improvements to the Construction and Destruction of Static Single Assignment Form*：lost-copy 和 swap 问题

### 自测

1. 「A 支配 B」的定义是什么？立即支配者为什么唯一？
2. 支配边界和 φ 节点的位置有什么关系？
3. 重命名阶段为什么要沿支配树做深度优先遍历？

## 开始

在 `bril-opt` 中新建 `dom` 和 `ssa` 模块，并加上 `--pass to-ssa`、`--pass from-ssa`。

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

### 任务 2：`to-ssa` `困难`

在支配边界插入 φ 节点，然后沿支配树重命名变量。

<details>
<summary>提示</summary>

- 对每个变量，从它的定值块出发，在迭代支配边界上插入 φ。插入的 φ 本身也是定值
- 重命名时为每个变量维护一个栈：进入块时压入新名字，离开块时弹出
- 处理后继块的 φ 参数时，用当前栈顶的名字。某条路径上变量未定义的情况要单独标记
- 函数参数视作入口块的定值

</details>

### 任务 3：`from-ssa` `中等`

把 φ 节点替换为前驱块末尾的复制指令。

<details>
<summary>提示</summary>

- 先拆分关键边：前驱有多个后继、且后继有多个前驱的边，中间插入一个新块
- 同一个块里的多个 φ 是并行赋值的，按顺序生成复制会出错。生成复制时检查依赖，必要时引入临时变量

</details>

## 测试

- 全部 benchmark 经过 `to-ssa | from-ssa` 往返后结果正确
- 用 Bril 仓库 `examples/` 中的 SSA 检查脚本确认 `to-ssa` 的输出满足每个变量只被赋值一次
- 记录往返前后的动态指令数，`from-ssa` 引入的复制会让它上升，这是预期内的

## 思考题

**Question 1.** 最小 SSA、剪枝 SSA（pruned SSA）和半剪枝 SSA 有什么区别？你的实现属于哪一种？

**Question 2.** 举一个例子，说明 `from-ssa` 直接按顺序插入复制会出错。

## 完成清单

- [ ] 两种支配算法结果一致
- [ ] 全部 benchmark 经过 `to-ssa | from-ssa` 往返后结果正确
- [ ] SSA 检查脚本通过
- [ ] 两道思考题写入 `notes/lab2.3-ssa.md`
