# Lab 2.1 frontend：微型类 C 前端与 IR 降级

这一步搭建编译器最前端的入口 `tinyc`：把一个极简类 C 语言子集解析成 AST、做基础类型检查，并降级到带内存扩展（`mem`）的 Bril JSON。重点不在复杂的语法分析理论，而在理解源代码里的作用域、控制流短路、局部可变变量和数组/指针寻址怎样映射成低级 IR。

## 准备

### 必读

- [Bril 语言规范](https://capra.cs.cornell.edu/bril/lang/)：重点读 `core` 与 [Memory 扩展](https://capra.cs.cornell.edu/bril/lang/mem.html)（`alloc`、`free`、`load`、`store`、`ptradd` 与 `ptr<T>` 类型）
- Bob Nystrom. [*Crafting Interpreters*](https://craftinginterpreters.com/) 第 4、6、8 章：扫描、递归下降与块级作用域
- Alex Kladov: [Simple but Powerful Pratt Parsing](https://matklad.github.io/2020/04/13/simple-but-powerful-pratt-parsing.html)：比传统多层语法更好写的表达式解析方法

### 选读

- Keith D. Cooper, Linda Torczon. *Engineering a Compiler* 第 5、7 章：中间表示与源码到 IR 的翻译
- Clang AST 到 LLVM IR 降级简介：重点看局部变量的 `alloca` + `load`/`store` 模式

### 自测

1. Pratt 解析用什么机制区分运算符的优先级和左右结合性？
2. 为什么 `a && b` 的短路求值不能翻译成一条普通的 `and` 指令，而必须拆成控制流分支？
3. Bril 中 `alloc`、`load`、`store`、`ptradd`、`free` 分别接收什么参数、返回什么类型？

## 开始

```bash
cd stage2-compiler
cargo new tinyc
```

`tinyc` 从标准输入读取源码，向标准输出打印 Bril JSON，从而可以直接管道喂给 `brili` 验证：

```bash
cargo run -q < examples/fib.tc | brili 10
```

本 lab 支持的极简类 C 子集规范如下：

- **类型**：`int`（64 位有符号整数）、`bool`、指针 `*T`（如 `*int`、`*bool`）以及无返回值 `void`
- **顶层**：函数定义 `fn name(a: int, ...) -> int { ... }`（`main` 的参数会映射到 Bril `main` 函数的入口参数）
- **语句**：
  - 变量声明与赋值：`let x: T = expr;`、`x = expr;`、`*p = expr;`、`p[i] = expr;`
  - 控制流：`if (cond) { ... } else { ... }`、`while (cond) { ... }`、`return expr;` / `return;`
  - 内置语句：`print(expr, ...);`、`free(p);`
- **表达式**：整数与布尔字面量、算术（`+ - * /`）、比较（`== != < <= > >=`）、逻辑（`&& || !`）、函数调用 `f(args...)`、内存操作 `alloc(n)`、`*p`、`p[i]`

## 任务

### 任务 1：词法、解析与类型检查 `中等`

实现词法分析器、递归下降 + Pratt 表达式解析器以及静态类型检查器。

<details>
<summary>提示</summary>

- 在环境符号表里用一个作用域栈管理块级 `{ ... }` 内的同名变量遮蔽（shadowing）
- 类型检查阶段需拦截：未声明变量、重复声明、赋值或算术左右操作数类型不一致、对非指针执行 `*p`/`p[i]`、`if`/`while` 条件非 `bool`、函数参数数量/类型及 `return` 类型不匹配
- 报错时附带行号和列号，后面的测试会方便很多

</details>

### 任务 2：AST → Bril（`core` + `mem`）降级 `中等`

遍历通过类型检查的 AST，生成合法的 Bril JSON。关键设计：所有 `let` 声明的局部可变变量先统一降级为栈槽式的 `alloc 1` + `store`/`load` 模式，而不是在前端尝试维护 SSA 命名。

<details>
<summary>提示</summary>

- 每个局部可变变量 `let x: T = init;` 降级为在函数入口或当前块生成一条 `x_slot: ptr<T> = alloc one`，初始化写成 `store x_slot init`；之后每次读 `x` 生成 `load x_slot`，写 `x` 生成 `store x_slot val`。在 Lab 2.4 实现 `mem2reg` 后，你会亲眼看到这些 `alloc`/`load`/`store` 被自动提升回纯 SSA 寄存器
- 若语言允许在循环内声明局部变量，注意每次循环或块离开时的 `free` 时机，或简化规定所有 `let` 槽在函数出口统一 `free`（最容易对接 `mem2reg`）
- `a && b` 降级为：`cond_a` 真则跳转计算 `b` 并把结果写入临时槽（或条件分支汇聚），假则短路为 `false`；编写测试验证右边带函数调用副作用时不会误执行
- `p[i]` 降级为 `elem_ptr = ptradd p i` 后接 `load elem_ptr` 或 `store elem_ptr val`
- 若控制流末尾没有显式 `return`，且返回类型为 `void`，补一条 `ret` 保证每个基本块都有合法归宿

</details>

### 任务 3：端到端测试集 `简单`

编写至少 6 个 `.tc` 测试程序并用 Turnt（或脚本）验证 `tinyc` 输出经 `brili` 运行的结果与预期一致，同时验证若干非法程序会报出类型/语法错误。

<details>
<summary>提示</summary>

- 必测场景建议包含：递归（如 `fib`）、`while` 循环累加、多级作用域变量遮蔽、带函数调用副作用的 `&&` / `||` 短路求值、`alloc(n)` 动态数组创建与冒泡排序/点积、多函数互调传指针

</details>

## 测试

- 6 个以上 `.tc` 测试程序经 `tinyc < prog.tc | brili` 的输出全部与预期一致
- 至少 3 个故意包含类型错误或未定义变量的 `.tc` 文件返回非零退出码并输出可读报错

## 思考题

**Question 1.** 为什么 Clang 等工业编译器前端普遍先把局部变量降级为栈内存操作（`alloca` + `load`/`store`），再交给中端 `mem2reg` 构造 SSA，而不是直接在前端生成 φ 节点？

**Question 2.** 为什么逻辑运算符 `&&` 和 `||` 必须在降级到 IR 这一步就展开成控制流基本块？把 `a && b` 直接翻译成先求值两边再做按位与会出什么语义错误？

## 挑战

**Challenge.** 给 `tinyc` 增加极简结构体支持（例如 `struct Point { x: int, y: int }`）：用字段偏移在降级阶段把 `p.y` 翻译成 `ptradd p offset` + `load`/`store`。

## 完成清单

- [ ] `tinyc` 通过 6+ 个端到端类 C 程序（经 `brili` 验证）及错误输入测试
- [ ] 查看生成的 Bril 文本，确认局部可变变量均按 `alloc`/`load`/`store` 降级
- [ ] 两道思考题写入 `notes/lab2.1-frontend.md`
