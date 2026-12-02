# Lab 2.2 dataflow：数据流分析框架

上一个：[Lab 2.1 local](lab1-local.md) · [阶段 2](README.md) · 下一个：[Lab 2.3 ssa](lab3-ssa.md)

这个 lab 写一个通用的数据流求解器，然后在它上面实现活跃变量、到达定值和常量传播三个分析，并用活跃变量做全局死代码删除。重点是框架设计，求解器不应依赖任何具体分析。

## 准备

### 必读

- CS 6120 [Lesson 4: Data Flow](https://www.cs.cornell.edu/courses/cs6120/2023fa/lesson/4/)
- *Engineering a Compiler* 9.1–9.2 节：迭代数据流分析、活跃变量

### 选读

- Lesson 4 页面上的扩展阅读：格（lattice）与单调框架的理论
- Anders Møller, Michael I. Schwartzbach. [*Static Program Analysis*](https://cs.au.dk/~amoeller/spa/) 第 4–5 章：格理论与数据流分析，讲得比课程更系统

### 自测

1. 活跃变量是前向还是后向分析？`meet` 是并集还是交集？
2. worklist 算法里，一个块的输出变化后，要把哪些块重新放进 worklist？
3. 什么是单调的 transfer 函数？为什么需要单调性？

## 开始

在 `bril-opt` 中新建 `dataflow` 模块。加一个 `--analyze <name>` 选项，把每个块入口和出口的分析结果打印出来，方便写快照测试。

## 任务

### 任务 1：通用求解器 `中等`

用 trait 描述一个分析：方向（前向 / 后向）、格元素类型、`meet` 与 `transfer`。求解器本身只依赖这个 trait。

```rust
trait Analysis {
    type Domain: Clone + Eq;
    const DIRECTION: Direction;
    fn boundary(&self) -> Self::Domain;
    fn init(&self) -> Self::Domain;
    fn meet(&self, a: &Self::Domain, b: &Self::Domain) -> Self::Domain;
    fn transfer(&self, block: &BasicBlock, input: &Self::Domain) -> Self::Domain;
}
```

<details>
<summary>提示</summary>

- 后向分析可以看成在反向 CFG 上做前向分析，求解器里只需要交换前驱和后继
- `boundary` 是入口块（前向）或出口块（后向）的初值，`init` 是其他块的初值，两者通常不同
- worklist 用 `VecDeque` 加一个「是否已在队列中」的标记，避免重复入队

</details>

### 任务 2：三个分析 `中等`

基于求解器实现活跃变量（Liveness）、到达定值（Reaching Definitions）和常量传播。

<details>
<summary>提示</summary>

- 到达定值的格元素是「定值点」的集合，定值点可以用 `(块编号, 指令下标)` 表示
- 常量传播的格元素是 `变量 → {未定义, 常量 c, 非常量}`。`meet` 两个不同常量得到「非常量」
- 函数参数在常量传播里一开始就是「非常量」

</details>

### 任务 3：全局死代码删除 `简单`

用活跃变量分析删除全局范围内结果不再活跃的赋值，和 Lab 2.1 的 TDCE 比较效果。

<details>
<summary>提示</summary>

- 块出口的活跃集合已知后，在块内从后往前扫描，逐条维护活跃集合
- 删掉一条指令可能让它的操作数也变成死的，需要迭代

</details>

## 测试

- 每个分析至少 5 个手写 Turnt 快照测试，覆盖循环、分支汇合、未初始化路径
- 全局 DCE 加入 Brench 配置，全部 benchmark 结果正确

## 思考题

**Question 1.** worklist 的初始顺序会影响结果吗？会影响收敛速度吗？前向分析用什么遍历顺序最快？

**Question 2.** 常量传播的格高度是多少？为什么这保证了算法终止？

## 完成清单

- [ ] 三个分析共用同一个求解器
- [ ] 每个分析至少 5 个快照测试
- [ ] 全局 DCE 在全部 benchmark 上结果正确，并报告与 TDCE 的指令数对比
- [ ] 两道思考题写入 `notes/lab2.2-dataflow.md`
