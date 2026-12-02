# Lab 2.5 loop：循环优化、GVN 与 UB 语义

这个 lab 用前面的支配树和 SSA 实现两个经典标量优化：循环不变代码外提（LICM）和全局值编号（GVN），同时显式引入工业编译器用于判断优化合法性的「精化语义（refinement）与未定义行为（UB）」，最后用 Brench 对比各个 pass 组合的效果。

## 准备

### 必读

- CS 6120 [Lesson 8: Loop Optimization](https://www.cs.cornell.edu/courses/cs6120/2023fa/lesson/8/)
- *Engineering a Compiler* 第 10 章：标量优化，重点是代码移动和冗余消除
- Briggs, Cooper, Simpson 1997: *Value Numbering*：基于支配树的值编号
- John Regehr: [A Guide to Undefined Behavior in C and C++](https://blog.regehr.org/archives/213)（第 1–2 篇，理解 UB 与优化合法性的关系）

### 选读

- CS 6120 [Lesson 7: LLVM](https://www.cs.cornell.edu/courses/cs6120/2023fa/lesson/7/)：看看工业编译器里这些 pass 长什么样
- [Alive2](https://github.com/AliveToolkit/alive2)（[在线版](https://alive2.llvm.org/ce/)）：用形式化精化验证优化 pass 是否引入了新的陷阱或 UB
- Wegman, Zadeck 1991: *Constant Propagation with Conditional Branches*：挑战任务 SCCP 的原始论文

### 自测

1. 自然循环怎样由回边确定？两个循环共享同一个头时怎么办？
2. 一条指令是循环不变的，需要满足什么条件？它能外提又需要满足什么条件？
3. 为什么 GVN 在 SSA 上比在非 SSA 上简单？

## 开始

在 `bril-opt` 中新建 `loops`、`licm`、`gvn` 模块。

## 任务

### 任务 1：识别循环 `中等`

基于支配树找出回边（目标支配源的边），求出每个自然循环的循环体，并为每个循环创建 preheader。

<details>
<summary>提示</summary>

- 回边 `n → h` 的循环体：从 `n` 出发沿前驱反向搜索，遇到 `h` 停止
- preheader 是新插入的块，它是循环头唯一的循环外前驱。原来指向循环头的循环外边都改指向它
- 在 SSA 上插入 preheader 时，循环头 φ 节点中来自循环外的参数也要相应合并

</details>

### 任务 2：LICM `中等`

把循环不变的指令外提到 preheader。按照精化（refinement）原则严格判定安全性：只能外提“无副作用且在原程序任意合法执行路径上都不会新增异常/陷阱（如除零、空指针解引用）”的指令，在笔记里写清你的判定规则。

<details>
<summary>提示</summary>

- 在 SSA 上，一条指令是循环不变的，当且仅当它的每个操作数都定义在循环外，或者由循环不变的指令定义。迭代标记直到不动点
- 从精化语义看，外提指令 `op` 到 preheader，相当于在原本可能一次都不执行的循环之前**无条件**执行了 `op`：
  - 若 `op` 是 `div`，除数可能为 0 时外提会引入原本不会发生的崩溃（除非该循环必定至少执行一次且 `op` 支配循环全部出口，或除数已证明非零）
  - 若 `op` 是 `load`，在引入 Lab 2.6 的别名分析前需保守禁止外提，避免循环内有 `store`/`call` 修改该内存或发生越界/空指针陷阱
  - 有写副作用的指令（`store`、`alloc`、`free`、`call`、`print`）不能外提

</details>

### 任务 3：GVN `困难`

在 SSA 上实现基于支配树的全局值编号，可以看作 Lab 2.2 的 LVN 沿支配树的推广。

<details>
<summary>提示</summary>

- 沿支配树做 DFS，进入块时在作用域化的哈希表里登记新值，离开块时撤销
- φ 节点的所有参数值编号相同时，可以把它替换成那个值
- 可以复用 Lab 2.2 里 LVN 的规范化和常量折叠逻辑，同样注意内存操作和 `call` 不参与纯表达式值编号

</details>

### 任务 4：Brench 报告 `简单`

用 Brench 跑全部 benchmark（包括 `benchmarks/core` 与 Lab 2.1 的 `tinyc` 用例），对比 `baseline`、`tdce+lvn`、`mem2reg+gvn+licm` 等组合的动态指令数，整理成表格。

## 测试

- 每个新 pass 都加入 Brench 配置，全部 benchmark 与 `tinyc` 用例没有 `incorrect`
- 为 LICM 写一个故意包含「可能除零的循环不变除法」且循环可能 0 次执行的快照测试，确认它没有被外提

## 思考题

**Question 1.** 用“精化语义（refinement）”解释：为什么在“可能一次都不执行的循环”中，把可能除零的 `div` 或可能越界的 `load` 外提到 preheader 是非法优化？如果一条纯加法指令 `add` 在循环条件前就外提了，为什么通常是安全的？

**Question 2.** pass 顺序会影响最终结果吗？从你的 Brench 数据里找一个例子。

## 挑战

**Challenge.** 在 SSA 上实现稀疏条件常量传播（SCCP），和 Lab 2.3 的常规常量传播比较效果。

## 完成清单

- [ ] LICM 和 GVN 在全部 benchmark 与 `tinyc` 用例上结果正确
- [ ] 包含除零保护测试用例并通过 Turnt 验证
- [ ] Brench 报告写入笔记，包含每个 pass 组合的指令数变化
- [ ] 两道思考题写入 `notes/lab2.5-loop.md`
