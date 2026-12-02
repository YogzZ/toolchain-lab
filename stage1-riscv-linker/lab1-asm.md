# Lab 1.1 asm：RISC-V 汇编与调用约定

这个 lab 让你读懂编译器生成的 RISC-V 汇编，并亲手写一个遵守调用约定的汇编函数。后面写链接器时要逐位修改指令编码，所以这里先掌握指令格式和栈帧。

## 准备

### 必读

- CS:APP 第 3 章（程序的机器级表示）：重点读 3.4–3.7 的数据传送、控制和过程调用。书里用 x86-64，读的时候留意哪些概念与指令集无关
- [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) Volume I：RV32I 和 RV64I 两章。重点是 R/I/S/B/U/J 六种指令格式，以及立即数在指令里怎样被拆开存放
- [RISC-V ELF psABI](https://github.com/riscv-non-isa/riscv-elf-psabi-doc)：「Calling Convention」一章，包括寄存器约定表和栈对齐要求
- [RISC-V Assembly Programmer's Manual](https://github.com/riscv-non-isa/riscv-asm-manual)：伪指令（`li`、`la`、`call`、`ret`）展开规则，汇编器指示符，`%hi` / `%lo` / `%pcrel_hi` 修饰符

### 选读

- David Patterson, Andrew Waterman. *The RISC-V Reader*（中译本《RISC-V 开放架构设计之道》）第 2–3 章：比 ISA 手册好读，解释了很多设计取舍
- CS:APP 第 6 章（存储器层次结构）：阶段 3 会用到，可以现在先读
- [Compiler Explorer](https://godbolt.org/)：选 `RISC-V rv64gc gcc`，实时看 C 代码对应的汇编

### 自测

读完材料后，你应该能回答下面的问题：

1. `sp`、`ra`、`s0`、`a0` 分别是什么用途？哪些寄存器由调用者保存，哪些由被调用者保存？
2. `call foo` 和 `li a0, 0x12345678` 分别会被汇编器展开成哪几条指令？
3. B 型和 J 型指令的立即数为什么要打乱顺序存放？

## 开始

```bash
cd stage1-riscv-linker
bash setup.sh
```

确认最后一行输出 `Exit code: 42`。

## 任务

### 任务 1：观察重定位 `简单`

对 `main.o` 和 `demo.elf` 分别执行：

```bash
riscv64-linux-gnu-readelf -r main.o
riscv64-linux-gnu-objdump -dr main.o
riscv64-linux-gnu-objdump -d demo.elf | grep -A 25 '<main>:'
```

找到 `main` 中调用 `add` 的指令，对比链接前后的机器码。把两条指令的 32 位编码按字段拆开写进笔记，标出链接器填入了哪些位，并从填入的值反推出 `add` 的地址。

<details>
<summary>提示</summary>

- `objdump -dr` 会把重定位项交织显示在对应指令下面，比单独看 `readelf -r` 直观
- 链接前 `auipc` 和 `jalr` 的立即数都是 0，重定位类型是 `R_RISCV_CALL_PLT`，后面通常还跟一个 `R_RISCV_RELAX`
- `jalr` 的 12 位立即数是有符号的。如果低 12 位的最高位为 1，`auipc` 那一侧的高 20 位要加 1 来补偿

</details>

### 任务 2：手写 `fib` `中等`

不借助编译器，在 `fib.S` 里手写递归版 `int fib(int n)`，由 C 的 `main` 调用并把 `fib(10)` 作为退出码返回。要求严格遵守 psABI：正确保存 `ra` 和用到的 callee-saved 寄存器，栈保持 16 字节对齐。

```bash
riscv64-linux-gnu-gcc -static main_fib.c fib.S -o fib.elf
qemu-riscv64 ./fib.elf; echo $?   # 期望 55
```

然后用调试器单步一次，观察递归时栈帧的增长：

```bash
qemu-riscv64 -g 1234 ./fib.elf &
gdb-multiarch -ex 'set architecture riscv:rv64' -ex 'target remote :1234' ./fib.elf
```

<details>
<summary>提示</summary>

- 文件开头用 `.globl fib` 导出符号，用 `.text` 放代码
- 典型的序言是 `addi sp, sp, -16`，然后 `sd ra, 8(sp)`、`sd s0, 0(sp)`；结语按相反顺序恢复，再 `ret`
- 递归需要在两次调用之间保存 `n` 和 `fib(n-1)` 的结果，想清楚它们放在 callee-saved 寄存器还是栈上
- `int` 是 32 位，RV64 上做 32 位加减可以用 `addw` / `addiw`，它们会对结果做符号扩展
- 在 gdb 里用 `b fib`、`info registers sp ra`、`x/4gx $sp` 观察栈

</details>

### 任务 3：对比优化级别 `简单`

写一个含循环的函数（例如数组求和），分别用 `-O0` 和 `-O2` 编译成汇编，列出 `-O2` 做了哪些变换。

```bash
riscv64-linux-gnu-gcc -O0 -S -fno-asynchronous-unwind-tables sum.c -o sum-O0.s
riscv64-linux-gnu-gcc -O2 -S -fno-asynchronous-unwind-tables sum.c -o sum-O2.s
```

<details>
<summary>提示</summary>

- `-fno-asynchronous-unwind-tables` 会去掉 `.cfi_*`（Call Frame Information）指示符，让汇编更好读。可以先不加这个参数编译一次看一眼：汇编器会用这些 `.cfi_*` 生成 `.eh_frame` 节，让 `gdb` 回溯调用栈以及 C++/Rust 在不保留帧指针的情况下做零开销异常/panic 栈展开
- 留意变量是留在寄存器还是写回栈、循环条件判断的位置、有没有强度削弱或循环展开。这些变换在阶段 2 会亲手实现

</details>

## 思考题

**Question 1.** `a0`–`a7` 用完之后，第 9 个整型参数放在哪里？结构体按值传递时 psABI 怎么处理？

**Question 2.** 为什么 RISC-V 用 `auipc` + `jalr` 两条指令完成远调用？单条 `jal` 的寻址范围是多少？

## 完成清单

- [ ] `setup.sh` 跑通，退出码为 42
- [ ] 笔记中有 `call add` 链接前后的指令编码对比，并反推出 `add` 的地址
- [ ] 手写的 `fib` 返回 55，且用 gdb 单步看过一次栈帧
- [ ] `-O0` / `-O2` 的变换列表和两道思考题写入 `notes/lab1.1-asm.md`
