# 本机 PC（Windows + WSL2）环境审计报告

- **审计时间**：2026-12-15
- **工作区目录**：`e:\edge-fl-seg`
- **审计方式**：纯只读命令实测采集（未安装、未升级、未修改任何系统环境）
- **状态说明**：本文第 1～3 节为**已实测验证**结果；第 4～5 节为基于实测数据给出的**风险提示与待确认规划项**。

---

## 1. Windows 宿主硬件与系统（已实测）

| 项目 | 实测结果 | 备注 |
|---|---|---|
| 操作系统 | Microsoft Windows 11 Home China（`10.0.26300`，`26H2`，Build `26300.9974`） | 支持 WSL2 与 GPU 透传 |
| CPU | AMD Ryzen 7 5800H with Radeon Graphics（16 逻辑处理器） | 算力充足 |
| 内存 | 总计 `15.87 GB`（检测时可用 `7.62 GB`） | WSL2 默认上限约 `7.7 GiB` |
| 磁盘 `C:` | 总 `475.69 GB`，**剩余 `30.22 GB`** | ⚠️ 偏紧（WSL2 虚拟磁盘通常位于 C 盘） |
| 磁盘 `E:` | 总 `387.62 GB`，**剩余 `32.21 GB`** | ⚠️ 偏紧（项目工作区 `e:\edge-fl-seg` 所在盘） |
| GPU | **NVIDIA GeForce RTX 3060 Laptop GPU** | 显存 `6144 MiB`（6 GB），Compute Capability `8.6`（Ampere），TDP `130W` |
| NVIDIA 驱动 | `621.24`（CUDA UMD 支持最高 `13.5`） | 驱动极新，支持现代 PyTorch CUDA 轮子 |
| 独立 CUDA Toolkit (`nvcc`) | **未安装**（`C:\Program Files\NVIDIA GPU Computing Toolkit\CUDA` 不存在） | 常规 PyTorch 训练使用 wheel 自带 CUDA runtime，暂不强制装独立 Toolkit |
| Git | `git version 2.54.0.windows.1` | 已配置 `user.name=YEE130513`、`user.email=2762496724@qq.com` |
| Python（宿主） | `Python 3.9.13`（`C:\Program Files\Python39\python.exe`），`pip 26.0.1` | 仅检测到 `numpy 2.0.2`，未装 PyTorch / ONNX / Flower |
| Conda / UV / Docker（宿主） | **均未安装**（常见路径 `anaconda3` / `miniconda3` / `miniforge3` / `Docker Desktop` 均不存在） | 建议后续在 WSL2 内使用轻量虚拟环境管理 |

---

## 2. WSL2 环境实测（已实测）

- **WSL 默认版本**：`2`（默认分发：`Ubuntu-20.04`）
- **WSL2 内核**：`6.18.33.2-microsoft-standard-WSL2`
- **分配内存 / Swap**：`7.7 GiB` RAM / `2.0 GiB` Swap

### 两个已安装 WSL2 发行版横向对比

| 检查项 | `Ubuntu-20.04`（默认 `*`） | `Ubuntu-24.04` |
|---|---|---|
| 系统版本 | `Ubuntu 20.04.6 LTS` | `Ubuntu 24.04.5 LTS` |
| 虚拟根盘已用 | `82 GB`（逻辑上限 `1007G`，物理受宿主盘约束） | `10 GB`（干净轻量） |
| GPU 透传 (`nvidia-smi`) | ✅ **已打通**（RTX 3060 Laptop 6GB，驱动 `621.24`） | ✅ **已打通**（RTX 3060 Laptop 6GB，驱动 `621.24`） |
| CUDA Toolkit (`nvcc`) | 未安装（无 `/usr/local/cuda*`） | 未安装（无 `/usr/local/cuda*`） |
| Python / pip | `Python 3.8.10` / `pip 20.0.2` | `Python 3.12.3` / `pip3` 未安装 |
| Conda / UV | 均未安装 | 均未安装 |
| 已装 AI 相关包（系统 Python） | `cv2 4.2.0`、`numpy 1.23.5`（无 torch/onnx/flwr/rknn） | 无 |
| Git | `git 2.25.1` | `git 2.43.0` |
| C/C++ 编译工具 | `gcc/g++ 9.4.0`、`cmake 3.16.3`、`make 4.2.1` | 未安装 |
| Docker | 未安装 | 未安装 |
| 代理环境变量 (`env`) | 未显式设置（需后续验证 TUN 模式穿透情况） | 未显式设置 |

---

## 3. 关联交付物校验（已实测）

- 共享项目规则已创建：[`.agents/rules/project-rules.md`](../.agents/rules/project-rules.md)（`trigger: always_on`）。
- 朋友端 Jetson 只读检查脚本已创建：[`scripts/check_jetson_env.sh`](../scripts/check_jetson_env.sh)，已在 WSL2 `Ubuntu-20.04` 下通过 `bash -n` 语法校验（退出码 `0`）。

---

## 4. 关键约束与风险预警（基于实测分析）

1. **磁盘空间是当前最大硬约束**：
   - `C:` 仅剩 `30.22 GB`，`E:` 仅剩 `32.21 GB`，且 `Ubuntu-20.04` 已占用约 `82 GB`。
   - **建议**：
     - 暂**不安装 Docker Desktop**（会额外吃掉十余 GB 磁盘和数 GB 内存，目前 WSL2 原生环境完全可以满足 PyTorch + Flower + RKNN-Toolkit2 需求）；
     - 虚拟环境优先选用轻量级的 **Miniforge** 或 **uv / venv**，避免完整版 Anaconda；
     - 数据集选型控制体量（如 CamVid、BDD100K 10K 语义分割子集或 Cityscapes 精简子集），避免在 C/E 盘囤积上百 GB 原始数据；有条件可适当清理 C/E 盘空间。
2. **6 GB 显存（RTX 3060 Laptop）规划**：
   - 支持 FP16/BF16 自动混合精度（Compute Capability `8.6`），训练轻量化实时语义分割模型（如 `PP-LiteSeg`、`DDRNet-23-slim`、`MobileNetV2-DeepLabV3+` 等）完全足够，但需合理控制输入分辨率（如 `512×512` 或 `512×1024`）与 `batch_size`。
3. **环境严格隔离要求**：
   - **PyTorch + Flower 训练环境** 与 **RKNN-Toolkit2 模型转换环境** 对 `numpy`、`onnx`、`protobuf`、`Python` 版本要求常有冲突，必须拆分为两个独立虚拟环境（甚至可以分别落到 `Ubuntu-24.04` 和 `Ubuntu-20.04`，视最终选定的 `rknn-toolkit2` 版本支持矩阵而定）。

---

## 5. 待验证 / 下一步行动项（尚未执行）

- [ ] **汇总 RK3588 板端审计**：在 `SSH: rk3588` 窗口生成 `docs/rk3588_env_audit.md`，确认板端 `librknnrt.so` 与 RKNPU 内核驱动版本（这将直接决定本机 WSL2 要安装哪一版 `rknn-toolkit2`）。
- [ ] **收集朋友端 Jetson 审计**：将 `scripts/check_jetson_env.sh` 发给朋友运行，回收 `jetson_env_audit.md`（以及朋友训练电脑的 GPU/OS/Python 信息）。
- [ ] **验证 WSL2 内网络连通性**：实测 WSL2 内访问 GitHub / PyPI（在 Clash TUN 模式下是否无需额外配代理）。
- [ ] **完成开源模型与框架选型**：结合 RK3588 + Jetson 实测版本，确定统一的轻量语义分割模型、数据集、ONNX opset 与 Flower 版本后再创建独立虚拟环境。
