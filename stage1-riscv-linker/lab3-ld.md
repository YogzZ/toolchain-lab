# Lab 1.3 ld：静态链接

这个 lab 用 Rust 写一个最小的 RISC-V 静态链接器 `rv-ld`。它读入多个 `.o`，合并段，解析符号，分配地址，处理重定位，最后写出能在 QEMU 里运行的可执行 ELF。解析部分复用 Lab 1.2 的代码。

## 准备

### 必读

- CS:APP 7.6–7.7：符号解析与重定位。7.7 的重定位算法伪代码是本 lab 的核心
- RISC-V psABI：「Relocations」一节的计算公式表（`S + A - P` 之类），以及 `R_RISCV_PCREL_LO12_I` 的特殊说明
- [ksco/rvld](https://github.com/ksco/rvld)：用 Go 写的教学 RISC-V 链接器，配套中文视频课程见仓库 README。按提交历史逐个阅读，每个提交对应一个小步骤
- [Ian Lance Taylor: Linkers 系列](https://www.airs.com/blog/archives/38) 第 1–10 篇

### 选读

- John R. Levine. *Linkers and Loaders* 第 4、6、7 章（存储分配、库、重定位）
- `riscv64-linux-gnu-ld --verbose`：GNU ld 的默认链接脚本，可以看到真实的段排列顺序和起始地址

### 自测

1. 强符号和弱符号冲突时，链接器按什么规则选择？
2. 写出 `R_RISCV_HI20` 和 `R_RISCV_LO12_I` 的计算公式。为什么 `HI20` 要加 `0x800` 再右移 12 位？
3. 可执行文件的 program header 为什么要求 `p_offset` 和 `p_vaddr` 对页大小同余？

## 开始

```bash
cd stage1-riscv-linker
cargo new rv-ld
```

在 `rv-ld/Cargo.toml` 里以路径依赖引入 Lab 1.2 的库：`rv-readelf = { path = "../rv-readelf" }`。

先准备一个不依赖 libc 的启动文件 `start.S`：调用 `main`，然后把返回值作为退出码执行 `exit` 系统调用。

```bash
riscv64-linux-gnu-gcc -c -fno-pic -fno-pie -fno-asynchronous-unwind-tables -mno-relax start.S main.c add.c
cargo run -- start.o main.o add.o -o out.elf
qemu-riscv64 ./out.elf; echo $?   # 期望 42
```

这几个编译参数各有作用：
- `-fno-pic -fno-pie`：Ubuntu 默认的交叉编译工具链往往会启用 PIE，从而产出 `R_RISCV_GOT_HI20` 等位置无关重定位，这里先关闭以聚焦静态链接核心模型
- `-fno-asynchronous-unwind-tables`：不生成 `.eh_frame` 栈展开表及其重定位项（如 `R_RISCV_32_PCREL`、`R_RISCV_ADD32`、`R_RISCV_SUB32`）
- `-mno-relax`：让编译器不产生 `R_RISCV_RELAX` 和 `R_RISCV_ALIGN`，relaxation 留到 Lab 1.4 处理

## 任务

### 任务 1：读入与合并段 `中等`

读取所有输入文件，把同名的输出段合并起来：`.text`、`.rodata`、`.data`、`.bss`。记录每个输入节在输出段中的偏移，后面计算符号地址要用。

<details>
<summary>提示</summary>

- 编译器可能产生 `.text.startup`、`.rodata.str1.8`、`.sdata`、`.sbss` 这样的节名，用前缀规则映射到输出段
- 每个输入节要按 `sh_addralign` 对齐后再拼接
- `.bss` 类节（`SHT_NOBITS`）只占地址，不占文件内容

</details>

### 任务 2：符号解析 `中等`

建立全局符号表：每个全局符号对应它的定义（哪个文件、哪个节、节内偏移）。报告未定义符号和重复定义的强符号，正确处理弱符号。

<details>
<summary>提示</summary>

- 局部符号只在本文件内可见，不进全局表，但重定位可能引用它们（例如 `.L` 开头的标签和 `STT_SECTION` 符号）
- 对 `SHN_COMMON` 符号，最简单的处理是在 `.bss` 中给它分配空间

</details>

### 任务 3：地址布局 `中等`

给输出段分配虚拟地址，生成两个 `PT_LOAD` segment：一个可读可执行（`.text`、`.rodata`），一个可读可写（`.data`、`.bss`）。然后算出每个符号的最终地址。

<details>
<summary>提示</summary>

- 起始地址可以用 `0x10000`，和 GNU ld 默认值一致
- 第二个 segment 的起始地址要满足 `vaddr % 0x1000 == offset % 0x1000`
- 链接器生成的符号（例如 `__global_pointer$`、`_end`）在这一步定义。不用 `gp` 的话，`start.S` 可以不初始化它

</details>

### 任务 4：重定位 `困难`

遍历所有 `.rela.*` 节，按 psABI 公式计算并写回指令或数据。至少支持：

- `R_RISCV_CALL_PLT`（静态链接时按 `R_RISCV_CALL` 处理）
- `R_RISCV_PCREL_HI20`、`R_RISCV_PCREL_LO12_I`、`R_RISCV_PCREL_LO12_S`
- `R_RISCV_HI20`、`R_RISCV_LO12_I`、`R_RISCV_LO12_S`
- `R_RISCV_64`、`R_RISCV_32`
- `R_RISCV_BRANCH`、`R_RISCV_JAL`

<details>
<summary>提示</summary>

- 先写一组小函数，分别把立即数编码进 I/S/B/U/J 型指令，并给每个函数写单元测试，和 `objdump` 的结果比较
- `PCREL_LO12` 引用的符号是 `auipc` 那条指令处的标签。你要找到那条 `auipc` 上的 `PCREL_HI20` 重定位，用它的目标地址和 `auipc` 的地址算出低 12 位
- 跳过目标节（`sh_info`）未并入输出段的 `.rela.*` 节（例如某些目标文件仍自带的 `.eh_frame` 或 `.debug_*` 重定位表），避免被无关节的重定位类型卡住
- 输出时检查范围：`BRANCH` 和 `JAL` 超出范围要报错，而不是静默截断

</details>

### 任务 5：写出 ELF `中等`

写出 ELF Header、Program Header Table 和各段内容，入口设为 `_start`。节头表可以省略，但写出它能让 `readelf` 和 `objdump` 更好用。

<details>
<summary>提示</summary>

- `qemu-riscv64` 只看 program header。程序跑不起来时，先用 `riscv64-linux-gnu-readelf -l out.elf` 检查 segment
- 用 `riscv64-linux-gnu-objdump -d out.elf` 反汇编结果，对照 GNU ld 链接同样输入的产物

</details>

## 测试

在 `rv-ld/tests/` 下放至少 3 个多文件测试用例，每个用例由若干 `.c` / `.S` 和期望的退出码组成，`cargo test` 时自动编译、链接、用 QEMU 运行。建议覆盖：

- 跨文件函数调用（`main.o` + `add.o`）
- 跨文件访问全局变量和 `.rodata` 字符串
- 未初始化全局数组（`.bss`）和函数指针表（`R_RISCV_64`）

另外写一个用例验证重复定义会报错。

## 思考题

**Question 1.** 为什么 `PCREL_LO12` 重定位要引用 `PCREL_HI20` 所在指令的标签，而不是直接引用目标符号？

**Question 2.** 链接器处理重定位时，为什么必须先完成全部符号的地址分配？有没有可能边布局边重定位？

## 挑战

**Challenge 1.** 支持 `.a` 静态库：只拉取能解析未定义符号的成员，并处理成员之间的循环依赖。

**Challenge 2.** 链接 `riscv64-linux-gnu` 自带的 glibc 或自己编译的 musl 的 `crt1.o`、`crti.o`、`libc.a`，让普通的 `printf` 程序跑起来。会遇到 TLS、`.init_array` 和 IFUNC 等额外问题。

## 完成清单

- [ ] `rv-ld` 链接 `start.o main.o add.o`，在 QEMU 中退出码为 42
- [ ] 至少 3 个多文件测试用例通过 `cargo test`
- [ ] 未定义符号和重复定义能给出可读的错误信息
- [ ] 两道思考题写入 `notes/lab1.3-ld.md`
