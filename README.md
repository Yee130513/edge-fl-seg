# edge-fl-seg

**基于联邦学习的异构边缘设备低功耗实时语义分割系统**

本项目面向真实异构边缘部署场景，构建「**双端 GPU 联邦协同训练（PyTorch + Flower）** + **异构边缘实时推理与低功耗优化（Rockchip RK3588S NPU / RKNN + NVIDIA Jetson GPU / TensorRT）**」的端到端工程系统。

---

## 1. 硬件与角色分工

| 端 | 硬件平台 | 负责任务 | 对应目录 |
|---|---|---|---|
| **我方本机** | Windows 11 + WSL2 + RTX 3060 Laptop (6 GB) | PyTorch 训练、Flower 联邦客户端/协调端、ONNX→RKNN 量化转换、文档与选型 | `segmentation/`、`federated/`、`export/`、`docs/`、`configs/` |
| **我方边缘端** | 野火 LubanCat-4 V1 (RK3588S, Ubuntu 20.04 `aarch64`) + Intel D435i | C++ / CMake / V4L2 / RGA / MPP / RKNN Runtime 实时推理与低功耗压测 | `edge/rk3588/` |
| **朋友端** | GPU PC + NVIDIA Jetson | Flower 另一联邦客户端 + Jetson TensorRT 实时推理与低功耗压测 | `federated/`（联调）、`edge/jetson/` |

---

## 2. 仓库目录结构

```text
edge-fl-seg/
├── .agents/rules/       # Antigravity 共享开发规范（两端同步生效）
├── configs/             # 共享模型接口与实验配置（分辨率、类别表、归一化参数等）
├── docs/                # 环境审计、共享进度记忆（PROJECT_STATE.md）、选型与实验报告
├── scripts/             # 通用工具脚本（如 Jetson 只读环境检查脚本）
├── segmentation/        # [本机窗口] PyTorch 语义分割模型、数据集加载与单机训练/评估
├── federated/           # [本机窗口 + 朋友联调] Flower 联邦客户端、服务端与聚合策略
├── export/              # [本机 WSL2] PyTorch → ONNX → RKNN 导出、校验与 INT8 量化
├── edge/
│   ├── rk3588/          # [SSH: rk3588 窗口] RK3588S 原生 C++ / CMake 推理流水线
│   └── jetson/          # [朋友端] Jetson TensorRT 推理流水线
└── models/              # 本地权重缓存目录（除 .gitkeep 外被 .gitignore 忽略，经 scp 同步）
```

---

## 3. 多端协作与同步规范

1. **代码、配置、文档与 AI 规则走 Git**：每次完成一个阶段任务后，更新 [`docs/PROJECT_STATE.md`](docs/PROJECT_STATE.md) 并 `git commit && git push`；另一端 `git pull` 即可同步代码与上下文记忆。
2. **模型权重与数据集不入 Git**：`.pt` / `.onnx` / `.rknn` / `.engine` 均已加入 `.gitignore`。本机完成模型转换后，使用 `scp` 同步到板端：
   ```powershell
   scp .\export\out\<model>.rknn rk3588:~/projects/edge-fl-seg/models/
   ```
3. **关键文档索引**：
   - 项目共享状态与进度记忆：[`docs/PROJECT_STATE.md`](docs/PROJECT_STATE.md)
   - 开发规范与安全红线：[`.agents/rules/project-rules.md`](.agents/rules/project-rules.md)
   - 本机环境审计：[`docs/pc_env_audit.md`](docs/pc_env_audit.md)
   - RK3588S 板端环境审计：[`docs/rk3588_env_audit.md`](docs/rk3588_env_audit.md)
   - 朋友端 Jetson 检查脚本：[`scripts/check_jetson_env.sh`](scripts/check_jetson_env.sh)
