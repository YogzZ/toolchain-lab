# Lab 1.2 elf：ELF 目标文件格式

这个 lab 用 Rust 写一个 `rv-readelf`。它不依赖任何 ELF 解析库，从原始字节中读出头部、节表、符号表和重定位表。Lab 1.3 的链接器会复用这里的解析代码，设计数据结构时要考虑这一点。

## 准备

### 必读

- CS:APP 7.1–7.5：编译驱动、静态链接、可重定位目标文件、符号和符号表
- [System V gABI](https://refspecs.linuxfoundation.org/elf/gabi4+/contents.html)：「ELF Header」「Sections」「String Table」「Symbol Table」「Relocation」几节，读的时候对照 `readelf` 的输出
- RISC-V psABI：「ELF Object Files」一章，包括 `e_flags` 的含义和重定位类型表

### 选读

- `man 5 elf`：本地就有的字段速查
- John R. Levine. *Linkers and Loaders* 第 3 章（目标文件）
- [Ian Lance Taylor: Linkers 系列](https://www.airs.com/blog/archives/38) 第 1–4 篇

### 自测

1. section 和 segment 有什么区别？一个可重定位目标文件里有 segment 吗？
2. 符号表里一个符号的名字是怎样找到的？它和 `.shstrtab` 是同一张字符串表吗？
3. `Elf64_Rel` 和 `Elf64_Rela` 的区别是什么？RISC-V 用哪一种？

## 开始

```bash
cd stage1-riscv-linker
cargo new rv-readelf
```

`Cargo.toml` 里不要添加 `object`、`goblin`、`elf` 之类的解析库。命令行参数解析可以用 `clap`，也可以手写。

## 任务

### 任务 1：ELF Header `简单`

定义 `Elf64_Ehdr` 对应的结构体，从文件开头解析出来，实现 `rv-readelf -h`。

<details>
<summary>提示</summary>

- 先检查 `e_ident`：魔数 `\x7fELF`、`EI_CLASS` 为 `ELFCLASS64`、`EI_DATA` 为小端。不满足就报错退出
- 用 `u16::from_le_bytes(buf[off..off + 2].try_into()?)` 这类写法逐字段读取，比 `unsafe` 地把字节转成结构体更安全，也不受对齐影响
- 写一个小的 `Reader` 辅助类型（持有 `&[u8]` 和偏移量），后面几个任务都会用到

</details>

### 任务 2：Section Header Table `简单`

解析全部节头，用 `e_shstrndx` 指向的 `.shstrtab` 解析节名，实现 `rv-readelf -S`。

<details>
<summary>提示</summary>

- 节头表位于 `e_shoff`，每项 `e_shentsize` 字节，共 `e_shnum` 项
- 节名是 `sh_name` 在 `.shstrtab` 里的偏移，读到 `\0` 为止

</details>

### 任务 3：符号表 `中等`

解析 `.symtab`，输出每个符号的值、大小、类型、绑定、可见性、所在节和名字，实现 `rv-readelf -s`。

<details>
<summary>提示</summary>

- 符号名所在的字符串表由 `.symtab` 节头的 `sh_link` 指定，通常是 `.strtab`
- `st_info` 的高 4 位是绑定（`LOCAL` / `GLOBAL` / `WEAK`），低 4 位是类型（`NOTYPE` / `FUNC` / `OBJECT` / `SECTION` …）
- `st_shndx` 有几个特殊值：`SHN_UNDEF`（0）、`SHN_ABS`、`SHN_COMMON`，输出时要区分

</details>

### 任务 4：重定位表 `中等`

解析所有 `SHT_RELA` 类型的节，输出偏移、类型名、符号名和 addend，实现 `rv-readelf -r`。

<details>
<summary>提示</summary>

- 每项 24 字节：`r_offset`、`r_info`、`r_addend`。`r_info >> 32` 是符号索引，`r_info & 0xffffffff` 是类型
- 重定位节的 `sh_link` 指向符号表，`sh_info` 指向被修改的那个节
- 类型编号到名字的映射照 psABI 的表写成一个 `match`，Lab 1.3 会频繁用到

</details>

### 任务 5：对比脚本 `简单`

写一个脚本，对 `main.o`、`add.o` 和 `demo.elf` 逐项比较 `rv-readelf` 与 `riscv64-linux-gnu-readelf -W` 的输出。

<details>
<summary>提示</summary>

- 完全复现 `readelf` 的列宽很费时间。可以只要求字段值一致：两边都用 `awk` 或 `sed` 规整空白后再 `diff`
- 建议先让 `main.o` 和 `add.o` 与系统 `readelf` 做到字段完全一致，再拿 `demo.elf` 做边界压力测试
- `demo.elf` 静态链接了完整的 glibc，节表、符号表和重定位表（如 `.rela.plt` 中的 `R_RISCV_IRELATIVE`、符号中的 `STT_GNU_IFUNC` 等 GNU 扩展条目）比 `.o` 复杂得多；同时可以留意 `-S` 输出里的 `.eh_frame` 与调试节。确保遇到未知的 GNU 扩展类型编号时能稳定输出十六进制或可读名，而不是崩溃

</details>

## 测试

```bash
cd rv-readelf
for f in ../main.o ../add.o; do
  for opt in -h -S -s -r; do
    diff <(cargo run -q -- $opt "$f" | tr -s ' ') \
         <(riscv64-linux-gnu-readelf -W $opt "$f" | tr -s ' ') \
      || echo "MISMATCH: $opt $f"
  done
done
```

`main.o` 和 `add.o` 没有 `MISMATCH` 输出即为核心通过；随后对 `../demo.elf` 运行 `-h -S -s -r`，确认无崩溃且关键字段（头部、节名、主要符号与重定位项）一致。如果你的输出格式和 `readelf` 不同，按你的规整方式调整这个脚本。

## 思考题

**Question 1.** `.bss` 在目标文件里占多少字节？在内存里呢？可执行文件 program header 里 `p_filesz` 和 `p_memsz` 的差值说明了什么？

**Question 2.** 为什么目标文件里的局部符号必须排在全局符号前面？`.symtab` 节头的 `sh_info` 记录了什么？

## 完成清单

- [ ] `rv-readelf -h -S -s -r` 对三个样例文件的输出与 `readelf` 字段一致
- [ ] 解析代码组织成库（`lib.rs`），方便 Lab 1.3 复用
- [ ] 两道思考题写入 `notes/lab1.2-elf.md`
