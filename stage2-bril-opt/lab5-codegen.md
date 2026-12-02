# Lab 2.5 codegen：RISC-V 后端

上一个：[Lab 2.4 loop](lab4-loop.md) · [阶段 2](README.md) · 下一阶段：[阶段 3](../stage3-gemm-opt/README.md)

阶段 1 处理机器码和目标文件，阶段 2 前四个 lab 处理 IR，两者之间还缺少从 IR 生成机器码的环节。这个 lab 给 `bril-opt` 加一个 RISC-V 后端，包括指令选择、寄存器分配和栈帧布局。后端输出汇编，再由你在 Lab 1.3 写的 `rv-ld` 链接，在 QEMU 里运行。做完后，从 IR 到可执行文件的每一步都由你自己实现。

这个 lab 对应业界一类常见工作：给已有的 IR 增加一个新目标的后端，并用差分测试验证它的正确性。LLVM 和 Cranelift 每支持一个新 ISA，都要做这件事。

## 准备

### 必读

- *Engineering a Compiler* 第 11 章（指令选择）、第 13 章（寄存器分配）
- Poletto, Sarkar 1999: *Linear Scan Register Allocation*（TOPLAS）：本 lab 采用的分配算法
- 复习 Lab 1.1 的调用约定笔记和 Lab 2.2 的活跃变量分析

### 选读

- Wimmer, Franz 2010: *Linear Scan Register Allocation on SSA Form*（CGO）：直接在 SSA 上做线性扫描
- Andrew W. Appel. *Modern Compiler Implementation in ML* 第 9–11 章：指令选择、活跃分析、图着色寄存器分配
- Yang, Chen, Eide, Regehr 2011: *Finding and Understanding Bugs in C Compilers*（PLDI）：Csmith 的论文，差分测试在工业编译器中的典型用法
- Chris Fallin: [regalloc2 设计文章](https://cfallin.org/blog/2022/06/09/cranelift-regalloc2/)：Lab 4.2 会再读一次，现在读可以先知道工业分配器比线性扫描多做了什么

### 自测

1. 把一条 IR 指令翻译成机器指令时，什么情况下需要多条指令？什么情况下多条 IR 指令可以合成一条？
2. 线性扫描在什么时候决定溢出（spill）一个变量？它选择溢出哪一个？
3. 调用一个函数前后，哪些寄存器的值需要由调用者保存？这对寄存器分配有什么影响？

## 开始

只处理 Bril core：`int`、`bool`、算术和比较、`br` / `jmp` / `ret`、`call`、`print`。

```text
stage2-bril-opt/
├── bril-opt/          # 新增 codegen 模块，--emit=riscv 输出汇编
└── runtime/
    ├── start.S        # 解析命令行参数，调用 main，退出
    └── print.S        # print 指令调用的运行时函数（用 write 系统调用）
```

一个程序从 Bril 到运行的完整流程：

```bash
bril2json < prog.bril | bril-opt --emit=riscv > prog.s
riscv64-linux-gnu-as prog.s -o prog.o
riscv64-linux-gnu-as runtime/start.S -o start.o
riscv64-linux-gnu-as runtime/print.S -o print.o
../stage1-riscv-linker/rv-ld/target/release/rv-ld start.o print.o prog.o -o prog.elf
qemu-riscv64 ./prog.elf 10
```

汇编器直接用 GNU as，写汇编器不在本 lab 的范围内。

## 任务

### 任务 1：运行时 `简单`

写 `start.S` 和 `print.S`。`start.S` 把 `argv` 里的字符串转成整数，按 Bril `main` 的参数个数放进 `a0`–`a7` 后调用 `main`。`print.S` 输出一个整数或布尔值，格式和 `brili` 一致。

<details>
<summary>提示</summary>

- 进程启动时 `sp` 指向 `argc`，后面紧跟 `argv` 指针数组
- RISC-V Linux 的 `write` 系统调用号是 64，`exit` 是 93
- 一次 `print` 可以有多个参数，用空格分隔，最后输出换行。运行时可以提供「输出一个值」和「输出空格 / 换行」两个函数，由后端生成调用序列

</details>

### 任务 2：指令选择 `中等`

把每条 Bril 指令翻译成使用虚拟寄存器的 RISC-V 指令，暂时不考虑物理寄存器的数量限制。

<details>
<summary>提示</summary>

- 先在 `from-ssa` 之后的程序上做，这样不用处理 φ
- 大常量用 `li` 伪指令，让汇编器展开；比较结果用 `slt`、`sltu`、`xor` 加 `seqz` 等组合得到 0 或 1
- `br cond .L1 .L2` 翻译成 `bnez cond, .L1` 加 `j .L2`。下一个块恰好是 `.L2` 时可以省掉跳转
- 先定义一个机器指令的 `enum`，带虚拟寄存器操作数，最后再打印成汇编文本。后面的任务都在这个数据结构上进行

</details>

### 任务 3：寄存器分配 `困难`

在机器指令上计算活跃区间，用线性扫描把虚拟寄存器分配到物理寄存器，放不下的溢出到栈。

<details>
<summary>提示</summary>

- 把基本块按某种顺序排成一条线，给每条指令编号，活跃区间是编号的闭区间。区间可以用 Lab 2.2 的活跃变量结果计算，跨越循环回边的变量区间要覆盖整个循环
- 先只用 callee-saved 寄存器（`s1`–`s11`）分配，跨调用就不用额外保存，正确后再加入 caller-saved 寄存器
- 溢出的虚拟寄存器在每次使用前从栈槽加载到保留的临时寄存器（例如 `t0`、`t1`），定义后写回
- 先写一个「全部溢出」的分配器作为对照，它几乎不可能出错，可以用来定位线性扫描的 bug

</details>

### 任务 4：调用约定与栈帧 `中等`

生成函数序言和结语：分配栈帧（栈槽、保存的 callee-saved 寄存器、`ra`），在调用点按 psABI 传参、保存仍活跃的 caller-saved 寄存器。

<details>
<summary>提示</summary>

- 栈帧大小在寄存器分配之后才知道，序言和结语最后生成
- 栈保持 16 字节对齐，和你在 Lab 1.1 手写 `fib` 时一样
- 递归的 benchmark（例如 `fib` 和 `ackermann` 类程序）最容易暴露栈帧错误

</details>

### 任务 5：差分测试 `中等`

写一个测试驱动：对每个程序，分别用 `brili` 解释执行和用你的后端编译到 QEMU 执行，比较输出。先跑 Bril 仓库的 `benchmarks/core`，再写一个随机 Bril 程序生成器扩大覆盖面。发现不一致时，把程序自动缩减到仍能复现问题的最小版本。

<details>
<summary>提示</summary>

- 从每个 benchmark 的 `# ARGS:` 注释读取参数
- 随机生成器要保证程序会终止、变量先定义后使用。可以只生成有界循环
- 缩减的最简单做法：反复尝试删除一条指令或一个块，删完仍然输出不一致就保留这次删除
- 把 `bril-opt` 的各个 pass 加入测试矩阵：`--pass tdce,lvn,to-ssa,gvn,licm,from-ssa` 之后再编译，同时测试优化器和后端

</details>

## 测试

- `benchmarks/core` 中你支持的全部程序，后端输出与 `brili` 一致
- 随机生成器连续跑 1000 个程序没有不一致
- 用 `riscv64-linux-gnu-objdump -d` 统计生成代码中的 load/store 数量，比较「全部溢出」和线性扫描两种分配器

## 思考题

**Question 1.** 指令选择在寄存器分配之前做，但指令选择的结果会影响寄存器压力。两者的顺序能交换吗？工业编译器怎么处理这个耦合？

**Question 2.** 你的差分测试发现过哪些 bug？它们分别出在优化器、后端还是运行时？哪一类 bug 只靠 benchmark 测不出来？

## 挑战

**Challenge 1.** 直接在 SSA 上做寄存器分配，在分配之后再消除 φ。

**Challenge 2.** 实现图着色寄存器分配，和线性扫描比较生成代码的质量和编译时间。

## 完成清单

- [ ] `benchmarks/core` 中支持的程序全部通过差分测试
- [ ] 随机测试 1000 个程序无不一致
- [ ] 两种分配器的 load/store 数量对比写入笔记
- [ ] 两道思考题写入 `notes/lab2.5-codegen.md`
- [ ] 写完[阶段总结](README.md#阶段总结)
