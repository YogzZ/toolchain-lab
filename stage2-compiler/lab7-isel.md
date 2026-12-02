# Lab 2.7 isel：RISC-V 后端一 —— 指令选择、运行时与端到端打通

前面六个 lab 完成了前端降级和中端优化。这个 lab 开始构建 RISC-V 后端：先写好运行时汇编支持（启动、打印和内存分配），再实现支持 Bril `core` + `mem` 与基础模式匹配的指令选择，配合一个简单稳妥的「全溢出」寄存器分配器和 psABI 栈帧生成，把 `tinyc` 写的类 C 程序一路编译、交给阶段 1 的 `rv-ld` 链接并在 QEMU 里跑通。

这一步先把端到端正确性完全立住；高效的寄存器分配和随机压力测试留到 Lab 2.8。

## 准备

### 必读

- *Engineering a Compiler* 第 11 章：指令选择（树模式匹配、peephole 融合思想）
- 复习 Lab 1.1 的 RISC-V 调用约定笔记、Lab 1.3 `rv-ld` 支持的重定位类型表

### 选读

- Andrew W. Appel. *Modern Compiler Implementation in ML* 第 9 章：指令选择与 Maximal Munch 算法

### 自测

1. 把一条 IR 指令翻译成 RISC-V 指令时，什么情况下需要多条机器指令？什么情况下多条 IR 指令可以合成为一条机器指令？
2. 进程刚从内核跳转到 `_start` 时，栈顶 `sp` 指向的内存布局里 `argc` 和 `argv` 分别在什么位置？
3. 为什么工业编译器后端开发新目标时，通常会先写一个“全部变量放栈上”的保底分配器跑通端到端，再接入复杂的寄存器分配器？

## 开始

支持 Bril `core` + `mem`：`int`、`bool`、`ptr`、算术和比较、`br`/`jmp`/`ret`/`call`/`print`、`alloc`/`free`/`load`/`store`/`ptradd`。

```text
stage2-compiler/
├── tinyc/
├── bril-opt/          # 新增 codegen 模块，--emit=riscv 输出汇编
└── runtime/
    ├── start.S        # 解析命令行参数，调用 main，退出
    ├── print.S        # print 运行时（支持 64 位整数含 i64::MIN、布尔、空格换行）
    └── alloc.S        # 基于 .bss arena 的简易 bump 分配器
```

从源码（或 `.bril`）到 QEMU 运行的完整流水线：

```bash
tinyc < prog.tc | bril-opt --pass mem2reg,inline,gvn,licm,memopt,from-ssa --emit=riscv > prog.s
riscv64-linux-gnu-as -mno-relax prog.s -o prog.o
riscv64-linux-gnu-as -mno-relax runtime/start.S -o start.o
riscv64-linux-gnu-as -mno-relax runtime/print.S -o print.o
riscv64-linux-gnu-as -mno-relax runtime/alloc.S -o alloc.o
../stage1-riscv-linker/rv-ld/target/release/rv-ld start.o print.o alloc.o prog.o -o prog.elf
qemu-riscv64 ./prog.elf 10
```

注意传给 `as` 的 `-mno-relax` 与 Lab 1.3 的 `rv-ld` 保持匹配；如果你已经完成了 Lab 1.4 的 linker relaxation，也可以去掉 `-mno-relax` 一起验证你的链接器！

## 任务

### 任务 1：运行时（`start.S`、`print.S`、`alloc.S`）`中等`

编写三个无 libc 依赖的汇编运行时文件：
- `start.S`：把栈上的 `argc`/`argv` 整数参数解析后按 psABI 放入 `a0`–`a7` 并调用 `main`，随后执行 `exit` 系统调用
- `print.S`：输出 64 位有符号整数（注意处理负数和 `i64::MIN` 边界）、`true`/`false`、空格与换行，格式与 `brili` 一致
- `alloc.S`：提供 `__bril_alloc(n_elements)` 和 `__bril_free(ptr)`，在 `.bss` 开辟一块静态 arena（例如 16 MiB），按 8 字节步长做 bump 指针分配（`free` 可先作空操作）

<details>
<summary>提示</summary>

- 进程启动时 `0(sp)` 是 `argc`，`8(sp)` 起是 `argv[0]`、`argv[1]`… 指针数组
- RISC-V Linux 的 `write` 系统调用号是 64，`exit` 是 93
- `alloc.S` 在 `.bss` 中定义静态堆空间并用 `la` 加载指针，恰好能全面检验你的 `rv-ld` 对 `.bss` 分配和 `PCREL_HI20`/`PCREL_LO12` 重定位的实现

</details>

### 任务 2：指令选择与基础模式匹配 `中等`

把 `from-ssa` 之后的 Bril IR 翻译成使用**无限虚拟寄存器**的 RISC-V 机器 IR 数据结构，并实现至少 3 类基础多指令融合模式（为阶段 3 的 Cranelift ISLE 与 LLVM TableGen 铺垫）：
1. **立即数算术融合**：`const k` + `add x k`（或 `sub`）当 `k` 在 `[-2048, 2047]` 内时，直接融合为 `addi`/`sub` 立即数形式（前提是常量无其他用途或配合 DCE 消除）
2. **比较与条件分支融合**：`cond = lt a b`（以及 `le`/`gt`/`ge`/`eq`/`ne`）紧接 `br cond .L1 .L2` 且 `cond` 只在此处使用时，直接融合为 `blt a, b, .L1` + `j .L2`（或 `bge` 等），省去显式物化 `0/1` 布尔值
3. **基址偏移访存融合**：`q = ptradd p offset_const` 后接 `load q` / `store q v`，当 `offset_const * 8` 落入 12 位有符号立即数范围时，融合为 `ld rd, imm(p)` / `sd rs, imm(p)`

<details>
<summary>提示</summary>

- 先定义一个强类型的机器指令 `enum`（带 `VReg` 或 `PReg` 操作数），所有后续遍（寄存器分配、栈帧重写、汇编打印）都在这个数据结构上进行
- `alloc n` 翻译成 `slli`（或 `n * 8`）后调用 `__bril_alloc`；`ptradd p idx` 翻译成 `slli tmp, idx, 3` 再 `add dst, p, tmp`（每个 Bril 元素统一按 8 字节存储最简单：`int`、`bool`、`ptr` 均为 64 位）
- 下一个基本块恰好就是假分支目标 `.L2` 时，可顺便省略紧随其后的 `j .L2`
- 实现模式匹配时，可以先扫一遍构造每个虚拟寄存器在本块内的「使用计数与定义指令表」，再安全地做局部折叠

</details>

### 任务 3：栈帧、调用约定与全溢出分配器 `中等`

先写一个最简单的**全溢出（all-spill）分配器**：给函数里每个虚拟寄存器在栈帧中分配固定 8 字节槽位，每条机器指令执行前从栈槽加载操作数到保留临时寄存器（如 `t0`、`t1`），执行后将目的寄存器写回栈槽；然后按 psABI 生成函数序言与结语（16 字节栈对齐、保存 `ra`、处理 `call` 传参，若参数超过 8 个则按 psABI 放栈上或明确处理）。

<details>
<summary>提示</summary>

- 这个分配器几乎不可能出现活跃区间或寄存器冲突 bug，不仅能让你在两天内跑通全链路，还能在 Lab 2.8 当作黄金对照定位线性扫描分配器的 bug
- 递归 benchmark（如 `fib` 和 `ackermann`）最容易暴露栈帧大小、偏移或 `ra` 保存错误

</details>

### 任务 4：端到端差分测试 `简单`

编写测试驱动脚本或 Rust 测试程序，对比 `brili` 解释执行和「`bril-opt --emit=riscv` → `as` → `rv-ld` → `qemu-riscv64`」的运行输出，跑通 Bril 仓库的 `benchmarks/core`、`benchmarks/mem` 中支持的程序以及 Lab 2.1 全部 `tinyc` 类 C 测试程序。

<details>
<summary>提示</summary>

- 从每个 `.bril` benchmark 的 `# ARGS:` 注释读取命令行参数
- 先测不带优化的 `from-ssa --emit=riscv`，再测带完整中端流水线 `--pass mem2reg,inline,gvn,licm,memopt,tdce,from-ssa --emit=riscv` 的组合

</details>

## 测试

- `benchmarks/core`、`benchmarks/mem` 中支持指令集的全部程序以及 Lab 2.1 的全部 `.tc` 程序，在 QEMU 上的输出与 `brili` 完全一致
- 用 `riscv64-linux-gnu-objdump -d` 检查至少 3 个包含分支、常量加法或指针偏移的程序，确认 3 类模式匹配融合规则均已生效

## 思考题

**Question 1.** 把 `lt + br` 融合为一条 `blt` 指令时，为什么必须确认 `cond` 变量没有在别处继续被读取（single-use）？如果在有多个使用者的情况下强行融合，需要怎么处理？

**Question 2.** 相比直接生成汇编字符串，先定义带虚拟寄存器的机器指令 IR 再在它上面做模式匹配、寄存器分配和栈帧插入，带来了哪些工程上的好处？

## 完成清单

- [ ] `runtime/`（`start.S`、`print.S`、`alloc.S`）编写完成并可通过 `rv-ld` 链接运行
- [ ] 指令选择支持 `core` + `mem` 以及至少 3 类基础融合模式
- [ ] 全溢出端到端测试在 `benchmarks/core`、`benchmarks/mem` 与 `tinyc` 用例上 100% 与 `brili` 一致
- [ ] 两道思考题写入 `notes/lab2.7-isel.md`
