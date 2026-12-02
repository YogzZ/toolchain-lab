# Lab 2.4 loop：循环优化与全局值编号

上一个：[Lab 2.3 ssa](lab3-ssa.md) · [阶段 2](README.md) · 下一个：[Lab 2.5 codegen](lab5-codegen.md)

这个 lab 用前面的支配树和 SSA 实现两个全局优化：循环不变代码外提（LICM）和全局值编号（GVN），最后用 Brench 对比各个 pass 组合的效果。

## 准备

### 必读

- CS 6120 [Lesson 8: Loop Optimization](https://www.cs.cornell.edu/courses/cs6120/2023fa/lesson/8/)
- *Engineering a Compiler* 第 10 章：标量优化，重点是代码移动和冗余消除
- Briggs, Cooper, Simpson 1997: *Value Numbering*：基于支配树的值编号

### 选读

- CS 6120 [Lesson 7: LLVM](https://www.cs.cornell.edu/courses/cs6120/2023fa/lesson/7/)：看看工业编译器里这些 pass 长什么样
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

把循环不变的指令外提到 preheader。只外提无副作用、外提后不会改变语义的指令，在笔记里写清你的判断条件。

<details>
<summary>提示</summary>

- 在 SSA 上，一条指令是循环不变的，当且仅当它的每个操作数都定义在循环外，或者由循环不变的指令定义。迭代标记直到不动点
- `div` 可能触发除零错误，`load` 可能读到循环里被修改的内存，都要单独考虑

</details>

### 任务 3：GVN `困难`

在 SSA 上实现基于支配树的全局值编号，可以看作 LVN 沿支配树的推广。

<details>
<summary>提示</summary>

- 沿支配树做 DFS，进入块时在作用域化的哈希表里登记新值，离开块时撤销
- φ 节点的所有参数值编号相同时，可以把它替换成那个值
- 可以复用 Lab 2.1 里 LVN 的规范化和常量折叠逻辑

</details>

### 任务 4：Brench 报告 `简单`

用 Brench 跑全部 benchmark，对比 `baseline`、`tdce+lvn`、`ssa+gvn+licm` 等组合的动态指令数，整理成表格。

## 测试

- 每个新 pass 都加入 Brench 配置，全部 benchmark 没有 `incorrect`
- 为 LICM 写一个故意包含「可能除零的循环不变除法」的快照测试，确认它没有被外提到可能不执行的路径上

## 思考题

**Question 1.** 把除法外提到循环外为什么可能不安全？LICM 怎么处理可能一次都不执行的循环？

**Question 2.** pass 顺序会影响最终结果吗？从你的 Brench 数据里找一个例子。

## 挑战

**Challenge.** 在 SSA 上实现稀疏条件常量传播（SCCP），和 Lab 2.2 的常量传播比较效果。

## 完成清单

- [ ] LICM 和 GVN 在全部 benchmark 上结果正确
- [ ] Brench 报告写入笔记，包含每个 pass 组合的指令数变化
- [ ] 两道思考题写入 `notes/lab2.4-loop.md`
