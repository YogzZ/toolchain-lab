# Lab 1.4 dyn：动态链接与 linker relaxation

这个 lab 分两部分。第一部分用现有工具跟踪一次动态链接的函数调用，理解 PLT、GOT 和动态链接器怎样配合。第二部分回到 `rv-ld`，实现 RISC-V 特有的 linker relaxation。

## 准备

### 必读

- MaskRay: [All about Global Offset Table](https://maskray.me/blog/2021-08-29-all-about-global-offset-table)
- MaskRay: [All about Procedure Linkage Table](https://maskray.me/blog/2021-09-19-all-about-procedure-linkage-table)
- MaskRay: [The dark side of RISC-V linker relaxation](https://maskray.me/blog/2022-07-10-riscv-linker-relaxation-in-lld)
- RISC-V psABI：「Linker Relaxation」一节

### 选读

- Ulrich Drepper: [How To Write Shared Libraries](https://www.akkadia.org/drepper/dsohowto.pdf) 第 1–2 章
- [Ian Lance Taylor: Linkers 系列](https://www.airs.com/blog/archives/38) 第 11–20 篇
- CS:APP 7.10–7.12：动态链接、位置无关代码

### 自测

1. 位置无关代码访问全局变量时，为什么要经过 GOT？
2. 第一次调用 PLT 项和第二次调用，执行路径有什么不同？
3. relaxation 删掉指令后，哪些东西的地址需要跟着调整？

## 开始

动态链接的 RISC-V 程序在 QEMU 中运行需要指定 sysroot：

```bash
riscv64-linux-gnu-gcc -fPIC -shared add.c -o libadd.so
riscv64-linux-gnu-gcc main.c -L. -ladd -o dyn.elf
qemu-riscv64 -L /usr/riscv64-linux-gnu -E LD_LIBRARY_PATH=. ./dyn.elf; echo $?
```

实现 relaxation 时，重新编译 Lab 1.3 的测试输入：保持 `-fno-pic -fno-pie -fno-asynchronous-unwind-tables`，只是**去掉** `-mno-relax`。

## 任务

### 任务 1：跟踪 PLT 调用 `中等`

对 `dyn.elf` 执行 `readelf -d`、`readelf -r`、`objdump -d -j .plt`，然后用 gdb 跟踪第一次调用 `add` 时的跳转路径：`main` → `add@plt` → GOT 项 → 动态链接器的解析函数 → `add`。第二次调用时再看一遍 GOT 项的内容。在笔记里画出流程图。

<details>
<summary>提示</summary>

- 用 `qemu-riscv64 -L /usr/riscv64-linux-gnu -E LD_LIBRARY_PATH=. -g 1234 ./dyn.elf` 启动，gdb 里 `set sysroot /usr/riscv64-linux-gnu`，这样能看到动态链接器的符号
- 在 `add@plt` 处打断点后用 `si` 逐条执行，并用 `x/gx` 查看 `.got.plt` 对应项
- 对比 `-E LD_BIND_NOW=1` 时的行为

</details>

### 任务 2：`R_RISCV_CALL` 迭代松弛 `中等`

先用不含 `.p2align` 的测试输入，给 `rv-ld` 加上函数调用松弛：当 `R_RISCV_CALL` / `R_RISCV_CALL_PLT` 后面跟着 `R_RISCV_RELAX`，且目标在 `jal` 的 ±1 MiB 范围内时，把 `auipc` + `jalr` 缩成一条 `jal`。删掉 4 个字节后，正确调整后续符号地址与其他重定位的偏移，并迭代收敛。同时添加一个 `--no-relax` 选项关闭这个功能。

<details>
<summary>提示</summary>

- 删除字节会让其他调用变近，原来不能 relax 的调用可能变得可以。最直观的做法是反复迭代直到没有字节被删除
- 为每个输入节维护「在偏移 X 处删除了 N 字节」的列表，用它把旧偏移映射到新偏移
- `jal` 的目标是 `ra` 时用 `jal ra, offset`，目标是尾调用（`jalr x0`）时用 `jal x0, offset`

</details>

### 任务 3：`R_RISCV_ALIGN` 对齐处理 `困难`

在任务 2 跑通的基础上，处理汇编器为 `.p2align` / `.align` 预留的 `R_RISCV_ALIGN` 重定位：由于前面的代码被删减，下一条指令的对齐位置会发生变化，需要删掉多余的 `nop` 填充字节使对齐重新满足要求。

<details>
<summary>提示</summary>

- `R_RISCV_ALIGN` 的 `r_addend` 表示汇编器预留的填充字节数（最多需要这么多字节的 `nop`）；计算当前地址距目标对齐边界还差多少字节，再把多余的填充字节删掉
- 删除对齐填充字节同样会改变后续符号和重定位偏移，记得复用任务 2 的偏移映射并纳入同一轮地址更新

</details>

## 测试

- 先用无 `.p2align` 的 Lab 1.3 全部测试用例，验证 relax 和 `--no-relax` 两种模式下退出码一致、`.text` 体积变小（用 `riscv64-linux-gnu-size` 对比）
- 再加入包含 `.p2align`（如 `.p2align 4`）的汇编用例，通过 `objdump -d` 确认对齐目标指令的虚拟地址满足对齐且运行正确

## 思考题

**Question 1.** 延迟绑定（lazy binding）省掉了什么开销，又带来了什么安全问题？`-z now` 和 RELRO 分别解决什么？

**Question 2.** 为什么 x86-64 基本不需要 relaxation，RISC-V 却很依赖它？relaxation 对增量链接和并行链接有什么影响？

## 挑战

**Challenge.** 实现 `R_RISCV_HI20` + `R_RISCV_LO12_*` 的 relaxation：目标地址在 `gp` ±2 KiB 范围内时改成基于 `gp` 的单条指令，这需要定义 `__global_pointer$` 并在 `start.S` 中初始化 `gp`。

## 完成清单

- [ ] PLT/GOT 跳转流程图写入笔记
- [ ] `R_RISCV_CALL` relaxation 与 `--no-relax` 结果一致、`.text` 体积变小
- [ ] 包含 `.p2align` 的 `R_RISCV_ALIGN` 用例验证通过
- [ ] 两道思考题写入 `notes/lab1.4-dyn.md`
