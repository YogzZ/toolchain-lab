# 阶段 4：工业级 Rust 工具链源码

上一阶段：[阶段 3](../stage3-gemm-opt/README.md) · [返回课程主页](../README.md)

前三个阶段写的是教学规模的工具。这个阶段阅读两个生产级的 Rust 项目：[wild](https://github.com/davidlattimore/wild) 链接器和 [Cranelift](https://github.com/bytecodealliance/wasmtime/tree/main/cranelift) 代码生成器。阅读时对照你在阶段 1、阶段 2 的实现，找出工业代码在性能、并行和正确性上多做了哪些工作。最后用 `rustc` 观察 ThinLTO 怎样让编译器和链接器协同工作。

## Labs

| Lab | 内容 | 产出 |
| --- | --- | --- |
| [4.1 wild](lab1-wild.md) | wild 链接器 | 流水线图、`layout.rs` 阅读笔记、链接时间对比 |
| [4.2 cranelift](lab2-cranelift.md) | Cranelift 代码生成器 | 编译流程图、e-graph 与 ISLE 阅读笔记 |
| [4.3 lto](lab3-lto.md) | ThinLTO | 三种 LTO 模式的观测报告 |

## 读源码的方法

这个阶段的 lab 以读代码为主，任务的完成标准是写出能回答具体问题的笔记。

- **先跑起来**：编译、跑测试、用它处理一个真实项目
- **带着问题读**：每个任务都给了要回答的问题，读完在笔记里回答，并附上源码位置（文件和函数名）
- **用工具验证**：用调试器、日志或临时加的打印语句确认自己的理解，不要只看代码
- **和自己的实现对照**：记录与 `rv-ld`、`bril-opt` 的差异，以及工业实现为什么这样做

## 阶段总结

做完 3 个 lab 后写一篇课程总结，放在 `notes/course-summary.md`：串起四个阶段，讲清一段 Rust 代码从源码到可执行文件经过的每一个环节，以及每个环节在本课程的哪个 lab 里亲手做过或读过。
