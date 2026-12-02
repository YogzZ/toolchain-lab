#!/usr/bin/env bash
set -e

echo "=== 1. 安装 RISC-V 交叉编译工具链与 QEMU（Ubuntu） ==="
sudo apt-get update
sudo apt-get install -y gcc-riscv64-linux-gnu binutils-riscv64-linux-gnu qemu-user

echo "=== 2. 生成双文件最小测试样例 ==="
cat << 'C_EOF' > add.c
int add(int a, int b) {
    return a + b;
}
C_EOF

cat << 'C_EOF' > main.c
extern int add(int a, int b);
int main() {
    return add(19, 23);
}
C_EOF

echo "=== 3. 编译为汇编(.s)、目标文件(.o)和静态可执行文件 ==="
riscv64-linux-gnu-gcc -O0 -S add.c main.c
riscv64-linux-gnu-gcc -O0 -c add.c main.c
riscv64-linux-gnu-gcc -static main.o add.o -o demo.elf

echo "=== 4. 使用 QEMU 运行并检查返回值（预期为 42） ==="
set +e
qemu-riscv64 ./demo.elf
echo "Exit code: $?"
set -e

echo "=== 5. 常用观察命令 ==="
echo "  查看重定位空洞: riscv64-linux-gnu-readelf -r main.o"
echo "  查看未链接反汇编: riscv64-linux-gnu-objdump -d main.o"
echo "  查看链接后反汇编: riscv64-linux-gnu-objdump -d demo.elf | grep -A 25 '<main>:'"
