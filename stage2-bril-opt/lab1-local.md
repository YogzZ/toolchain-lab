# Lab 2.1 local：CFG 与局部优化

[阶段 2](README.md) · 下一个：[Lab 2.2 dataflow](lab2-dataflow.md)

这个 lab 搭建 `bril-opt` 的基本结构：读写 Bril JSON、切分基本块、构建 CFG。然后实现两个只看单个基本块的优化：平凡死代码删除（TDCE）和局部值编号（LVN）。

## 准备

### 必读

- CS 6120 [Lesson 2: Representing Programs](https://www.cs.cornell.edu/courses/cs6120/2023fa/lesson/2/)：看视频，跟着把基本块切分写一遍
- CS 6120 [Lesson 3: Local Analysis & Optimization](https://www.cs.cornell.edu/courses/cs6120/2023fa/lesson/3/)
- [Bril 语言规范](https://capra.cs.cornell.edu/bril/lang/)：core 部分的指令、标签和函数

### 选读

- *Engineering a Compiler* 8.1–8.4 节：优化的范围划分、局部值编号
- Bril 仓库 `examples/` 下的 Python 参考实现（`form_blocks.py`、`tdce.py`、`lvn.py`），写完自己的版本后再对照

### 自测

1. 基本块的入口和出口由哪些指令决定？一个没有标签、紧跟在 `jmp` 后面的指令属于哪个块？
2. LVN 表的三列分别是什么？
3. 「块内被覆盖前没被读过的赋值」为什么可以删掉？跨块时还成立吗？

## 开始

```bash
cd stage2-bril-opt
cargo new bril-opt
```

先实现一个什么都不做的 pass：读 JSON、写 JSON。用 `bril2json < prog.bril | cargo run -q | bril2txt` 确认往返不改变程序。

## 任务

### 任务 1：CFG `简单`

把函数切分成基本块，构建 CFG（每个块的前驱和后继），支持输出 Graphviz `dot` 格式。

<details>
<summary>提示</summary>

- 终结指令是 `jmp`、`br`、`ret`。没有终结指令的块会顺序执行到下一个块（fall through）
- 给没有标签的块生成一个名字，后面输出 `dot` 和调试都会用到
- 用 `bril-opt --dot | dot -Tpng -o cfg.png` 生成几个 benchmark 的 CFG 图，检查结构是否正确

</details>

### 任务 2：TDCE `简单`

删除结果从未被使用的指令，以及块内被覆盖前没被读过的赋值，迭代到不动点。

<details>
<summary>提示</summary>

- 有副作用的指令（`print`、`call`、`store` 等）不能删，即使没有目的变量被使用
- 第一类删除是全函数范围的，第二类是块内的。两类交替执行直到没有变化

</details>

### 任务 3：LVN `中等`

实现局部值编号，支持公共子表达式消除、复写传播和常量折叠。

<details>
<summary>提示</summary>

- 值的键是 `(op, 参数的值编号...)`，对可交换运算把参数编号排序
- 变量在块内被重新赋值时，旧值可能还被表里的条目引用。常见处理办法是把会被覆盖的定义改名成新的临时变量
- 常量折叠要小心除以零和整数溢出，Bril 的 `int` 是 64 位有符号整数
- `call` 和内存操作不参与编号

</details>

## 测试

- 用 Turnt 给每个 pass 写快照测试：`tests/tdce/*.bril`、`tests/lvn/*.bril`，配置见 Turnt 文档
- 用[阶段说明](README.md#评测方式)里的 Brench 配置跑全部 `benchmarks/core`，没有 `incorrect`

## 思考题

**Question 1.** LVN 对 `add a b` 和 `add b a` 应该给出同一个编号吗？对 `sub` 呢？

**Question 2.** 局部优化看不到跨块的信息。举一个 LVN 无法优化、但全局分析能优化的例子。

## 挑战

**Challenge.** 让 LVN 识别代数恒等式，例如 `mul x 1`、`add x 0`、`sub x x`。

## 完成清单

- [ ] `bril-opt --pass tdce,lvn` 在全部 benchmark 上结果正确
- [ ] 报告平均动态指令数降幅
- [ ] 两道思考题写入 `notes/lab2.1-local.md`
