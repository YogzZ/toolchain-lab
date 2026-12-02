# 阶段 1：RISC-V 与链接器

这个阶段从机器指令开始，逐层往上。你会先读懂 RISC-V 汇编和调用约定，再解析 ELF 目标文件，然后用 Rust 写一个静态链接器，把多个 `.o` 链接成可执行文件。最后两个 lab 研究动态链接和 ABI，看这些机制怎样扩展到跨库、跨语言的场景。

做完这个阶段，你应该能解释一条 `call` 指令从源码到最终地址经过了哪些步骤。

## Labs

| Lab | 内容 | 产出 |
| --- | --- | --- |
| [1.1 asm](lab1-asm.md) | RISC-V 汇编与调用约定 | 手写汇编 `fib`、链接前后指令对比 |
| [1.2 elf](lab2-elf.md) | ELF 目标文件格式 | `rv-readelf` |
| [1.3 ld](lab3-ld.md) | 静态链接 | `rv-ld` 迷你静态链接器 |
| [1.4 dyn](lab4-dyn.md) | 动态链接与 linker relaxation | PLT/GOT 跟踪笔记、`rv-ld` relaxation |
| [1.5 abi](lab5-abi.md) | ABI 分层 | 分层图、`cdylib` ABI 破坏实验 |

## 环境

```bash
bash setup.sh
sudo apt-get install -y gdb-multiarch   # Lab 1.1 起用于调试 QEMU 中的程序
```

`setup.sh` 会安装 `gcc-riscv64-linux-gnu`、`binutils-riscv64-linux-gnu`、`qemu-user`，然后编译 `add.c` + `main.c` 并在 QEMU 里运行，退出码应为 `42`。之后几个 lab 都以这两个文件为最小样例；其中 Lab 1.3 手写静态链接器时，会用 `-fno-pic -fno-pie -fno-asynchronous-unwind-tables -mno-relax` 编译测试输入，避免默认生成的 PIE 与展开表干扰起步阶段。

Rust 代码按 lab 分目录放在这里：

```text
stage1-riscv-linker/
├── setup.sh
├── rv-readelf/   # Lab 1.2
├── rv-ld/        # Lab 1.3、1.4
└── abi-demo/     # Lab 1.5
```

## 阶段总结

做完 5 个 lab 后写一篇 1500 字左右的总结，放在 `notes/stage1-summary.md`：以 `main.c` 调用 `add` 为线索，回顾从汇编、目标文件、符号解析、重定位到装载运行的完整过程，并说明动态链接在哪些环节改变了这个过程。
