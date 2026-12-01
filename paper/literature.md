# CoralNPU 容错研究参考文献

首轮阅读可从 Barbirotta 等人的向量指令复制、Libano 等人的矩阵乘检错、He 等人的加速器注错评估入手。三篇分别对应 CoralNPU 的 RVV 实现、VME 设计取舍和实验方法。下列六篇均已取得本地或公开全文，并核对了笔记涉及的段落。

## 向量指令复制与提交前检查

**Barbirotta, M., Minervini, F., Rojas Morales, C., Cristal, A., Unsal, O., & Olivieri, M. (2024). Enhancing Fault Tolerance in High-Performance Computing: A Real Hardware Case Study on a RISC-V Vector Processing Unit. IEEE Open Journal of the Computer Society, 5.**

最贴近本项目 RVV 的工作。Vitruvius+ 把受保护的向量算术指令复制成 EVEN/ODD 两份，在每个 lane 比较两份执行结果生成的 ECC 编码值，失配时阻止提交。对照 CoralNPU 时，值得逐项核对受保护的指令、比较的数据以及失配后如何恢复。原文对访存指令和拆成多个微操作的指令单独说明，见第 IV 节，尤其是第 560–561 页。[期刊 DOI](https://doi.org/10.1109/OJCS.2024.3468895) · [本地全文](<../reference/Barbirotta 等 - 2024 - Enhancing Fault Tolerance in High-Performance Computing A Real Hardware Case Study on a RISC-V Vect.pdf>)

两个可直接回查的数字：作者以整个 VPU 为面积基准，报告开销为 7.5%，其中寄存器文件 ECC 占 6.83 个百分点，指令复制支持占 0.67 个百分点。注错实验中，记分板发现与 Spike 参考结果不一致的比例由 14.4% 降到 3.7%，作者据此报告逃逸错误相对减少约 75%。超时或挂起单列，分别为 8.8% 和 8.7%。引用时应保留事件类别和分母。见第 V 节，尤其是第 561、563 页。[期刊全文入口](https://doi.org/10.1109/OJCS.2024.3468895)

**Austin, T. M. (1999). DIVA: A Reliable Substrate for Deep Submicron Microarchitecture Design. MICRO.**

DIVA 在通用处理器流水线的提交阶段设置独立功能检查器，只允许通过检查的结果更新体系结构状态。它为“在哪个时刻还能拦住错误结果”提供了经典参照。读 CoralNPU 的 RVV 写回和 VME 延迟写入逻辑时，可以对照两点：检查器从哪里取得可信输入，发现不一致时哪些状态已经可见。[论文全文](https://people.eecs.berkeley.edu/~kubitron/courses/cs252-F00/handouts/papers/p196-austin.pdf)

## 矩阵引擎的检错与重算

**Huang, K.-H., & Abraham, J. A. (1984). Algorithm-Based Fault Tolerance for Matrix Operations. IEEE Transactions on Computers, C-33(6), 518–528.**

矩阵算法级容错（ABFT）的基础文献。作者把校验和编码进矩阵，利用输入与输出间的代数关系检查计算。第 II 节给出处理模块故障模型，第 IV 节讨论矩阵运算。引用检测或纠正能力时，需同时说明校验方式和单个处理模块失效的假设。对 VME，这篇适合解释矩阵乘为什么能做专用校验；命令发射、目的地址选择和提交顺序的保护需要另外分析。[DOI](https://doi.org/10.1109/TC.1984.1676475) · [全文](https://people.bordeaux.inria.fr/gaupy/ressources/teachings/2019/algo_hpc/articles-2019/abft.pdf)

**Libano, F., Rech, P., & Brunhaver, J. (2023). Efficient Error Detection for Matrix Multiplication with Systolic Arrays on FPGAs. IEEE Transactions on Computers.**

把 ABFT 落到 FPGA 脉动阵列的实现案例。作者利用持续性故障在矩阵乘中的传播规律降低检查成本。在三种 CNN 上，作者报告额外算术运算量低于 1%。把这项结果与 CoralNPU 对照时，需要分别记录阵列资源、附加运算量和整个 VME 的综合面积，三者的分母不同。可优先核对原文的故障模型，再看开销图表。[DOI](https://doi.org/10.1109/TC.2023.3248282) · [作者机构全文](https://iris.unitn.it/bitstream/11572/376659/2/TC_2021_ASU_UFRGS_POLITO__Rev1_.pdf)

**Zhao, Y., Wang, K., & Louri, A. (2022). FSA: An Efficient Fault-tolerant Systolic Array-based DNN Accelerator Architecture. ICCD.**

FSA 面向阵列中永久失效的处理单元（PE），使用共享重算模块接手这些 PE 的计算。和 CoralNPU 的时间复制一起读，可以具体区分两种恢复条件：瞬态扰动消失后，在原硬件重试可能得到正确结果；永久失效时，FSA 把计算转给另一套资源。阅读时关注作者如何识别需要接手的运算，以及重算如何影响延迟和推理结果。[作者团队全文](https://hpcat.seas.gwu.edu/assets/files/ICCD_22_Camera_Ready.pdf)

## 加速器注错与结果解释

**He, Y., Balaprakash, P., & Li, Y. (2020). FIdelity: Efficient Resilience Analysis Framework for Deep Learning Accelerators. MICRO, 270–281.**

FIdelity 根据加速器数据流和调度规律，把硬件逻辑中的瞬态错误映射到软件可见的计算影响，再用 NVDLA 的 RTL 注错验证映射。作者用约 6 万次实验验证模型，随后用经验证的模型进行了约 4600 万次注错。对 CoralNPU 最有价值的是这种分层：一个触发器受扰、一次矩阵结果出错、一次推理输出改变，分别属于不同的观测层级。比较实验结果时，应注明在哪一层注入、在哪一层判断错误，以及是否允许硬件重试。[DOI](https://doi.org/10.1109/MICRO50266.2020.00033) · [会议全文](https://microarch.org/micro53/papers/738300a270.pdf)

## 下一轮检索线索

| 仍需文献回答的问题 | 建议检索式 | 筛选依据 |
|---|---|---|
| 向量或矩阵指令的部分结果已产生时，怎样保证可以安全重放？ | `("vector processor" OR "matrix accelerator") AND (replay OR rollback) AND ("fault tolerance" OR "soft error")` | 优先包含提交边界、输入保留和恢复过程的 RTL 或芯片论文。 |
| 两次执行共享队列项或操作数时，哪些错误会同时影响两份结果？ | `("instruction replication" OR "temporal redundancy") AND ("shared operands" OR "issue queue" OR "reservation station") AND ("soft error" OR parity)` | 优先说明保护对象和校验边界的实现，尤其关注队列负载、标签和选择逻辑。 |
| 门级注错中，不同故障位置和激活时间怎样抽样，错误率的分母怎样定义？ | `("fault injection" AND "statistical sampling") AND ("gate level" OR RTL) AND ("soft error" OR transient)` | 优先给出抽样总体、置信区间、屏蔽错误和静默数据损坏判据的原始研究。 |
