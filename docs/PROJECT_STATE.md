# 项目共享状态与进度记忆（PROJECT_STATE）

> **定位**：本文件是「本机 Windows 窗口（`e:\edge-fl-seg`）」、「远程 `SSH: rk3588` 窗口（`/home/cat/projects/edge-fl-seg`）」以及朋友端之间的**统一状态与上下文同步文件**。  
> **使用约定**：每完成一个阶段任务，由对应窗口更新本文件并 `git push`；另一窗口 `git pull` 后优先阅读本文件，即可对齐最新目标、硬件约束与待办。

- **最后更新**：2026-12-15（由本机 Windows 窗口更新）
- **当前阶段**：**Phase 1（开发前准备：环境摸底 → 仓库初始化 → 开源技术选型）**

---

## 1. 项目总目标与四阶段路线图

- **项目名称**：基于联邦学习的异构边缘设备低功耗实时语义分割系统（`edge-fl-seg`）
- **四阶段路线**：
  1. **Phase 1 — 准备与选型（当前）**：三端只读环境摸底、Monorepo 与共享规则落地、敲定「轻量化语义分割模型 + 数据集 + Flower + RKNN/TensorRT」统一技术方案。
  2. **Phase 2 — 单机最小闭环 MVP**：本机 PyTorch 单机训练并导出首个 `.onnx` → WSL2 转 `.rknn`（FP16/INT8）→ `scp` 推至 RK3588S → 板端 C++（先图片/视频后接入 D435i V4L2 + RGA + RKNN）跑通实时推理并测出基线 FPS/延迟/内存。
  3. **Phase 3 — 真实异地联邦学习**：搭建我方电脑 + 朋友电脑两节点真实 Flower 联邦训练（本地数据不上传，先跑通 FedAvg，再对比 FedProx 与本地独立/集中式训练的 mIoU 收敛表现）。
  4. **Phase 4 — 异构部署与低功耗优化**：同一全局联邦模型同步部署到 RK3588S（RKNN）和 Jetson（TensorRT）；开展 INT8 量化、RGA 硬件加速、多线程流水线、动态分辨率/帧率与 NPU 调频等低功耗对比评测。

---

## 2. 已实测验证的环境与核心约束（请两端共同遵守）

### 2.1 我方本机（详单见 [`docs/pc_env_audit.md`](pc_env_audit.md)）
- **硬件**：Windows 11 Home / AMD Ryzen 7 5800H / 15.87 GB RAM / **NVIDIA RTX 3060 Laptop GPU（6 GB 显存，算力 8.6，驱动 621.24）**。
- **WSL2**：已装 `Ubuntu-20.04`（默认，已用 82 GB）和 `Ubuntu-24.04`（干净，已用 10 GB），**两者均已实测打通 `nvidia-smi` GPU 透传**；暂未装 Conda / uv / Docker / 独立 `nvcc`。
- **关键约束**：**`C:` 仅剩 `30.22 GB`，`E:` 仅剩 `32.21 GB`**；选数据集和建虚拟环境必须轻量克制，暂不装 Docker Desktop。

### 2.2 我方边缘端（详单见 [`docs/rk3588_env_audit.md`](rk3588_env_audit.md)）
- **硬件与系统**：野火 **LubanCat-4 V1（RK3588S）**，Ubuntu 20.04.6 LTS (`aarch64`)，Linux 5.10.160，7.7 GiB RAM（`Swap = 0 B`），可用磁盘 `26 GiB`，SSH 别名 `rk3588`（`cat@192.168.1.100`，免密与 Clash `192.168.1.101:7897` 代理已通）。
- **已就绪组件**：`GCC/G++ 9.4.0`、`CMake 3.16.3`、`GDB 9.2`、`OpenCV 4.2.0`、`librga 2.2.0`（含 `im2d.h`）、`librockchip_mpp 1.5.0`、`v4l-utils 1.18.0`、`librealsense2 2.50.0`、DMA-BUF 内存堆、NPU 8 档调频（`300–1000 MHz`）。
- **关键约束与决策**：
  - **RKNPU 内核驱动为 `0.9.8`**（支持 `RKNN-Toolkit2 2.x`），但系统预装 `/usr/lib/librknnrt.so` 为较老的 **`1.6.0`** 且**缺失 `rknn_api.h`**。
  - **既定策略（严禁覆盖系统库）**：后续在工程内（`edge/rk3588/third_party/rknn/`）独立放置与 PC 端 `RKNN-Toolkit2` 同版本的 `rknn_api.h` + `aarch64/librknnrt.so`，通过 CMake `RPATH` 优先链接，不动 `/usr/lib/librknnrt.so`。
  - **编译注意**：因 `Swap = 0 B`，板端 C++ 编译建议限制在 `make -j4`。
- **摄像头条件**：用户手头已有 **Intel RealSense D435i**（目前尚未插到板子上，待插上后用 `v4l2-ctl --list-devices` 实测确认 RGB 对应的 `/dev/video*` 节点）；MVP 阶段先支持图片/视频输入，并面向 V4L2 RGB 采集设计接口，深度/IMU 留作后期可选扩展。

### 2.3 朋友端（待回收）
- 只读检查脚本 [`scripts/check_jetson_env.sh`](../scripts/check_jetson_env.sh) 已生成并通过 `bash -n` 语法检查，待朋友在 Jetson 运行回传 `docs/jetson_env_audit.md` 及训练电脑配置。

---

## 3. 已完成里程碑清单

- [x] 打通 Windows ↔ LubanCat-4 免密 SSH (`rk3588`)、板端代理联网与双 Antigravity 窗口
- [x] 完成本机 PC + WSL2 只读环境审计（[`docs/pc_env_audit.md`](pc_env_audit.md)）
- [x] 完成 RK3588S 板端只读环境审计并同步至本机（[`docs/rk3588_env_audit.md`](rk3588_env_audit.md)）
- [x] 固化共享开发规范（[`.agents/rules/project-rules.md`](../.agents/rules/project-rules.md)）
- [x] 生成朋友端 Jetson 只读检查脚本（[`scripts/check_jetson_env.sh`](../scripts/check_jetson_env.sh)）
- [x] 初始化 Monorepo 目录骨架、`.gitignore`、`README.md` 与本地 Git 仓库

---

## 4. 下一步待办（按窗口分工）

### 本机窗口（Windows / WSL2）
1. [ ] 推送本地 `main` 分支至 GitHub 远程仓库（用户创建空仓库后执行）。
2. [ ] 撰写开源技术选型报告 `docs/tech_selection.md`（结合 RTX 3060 6GB / 磁盘 30GB / RKNPU 0.9.8 / TensorRT 敲定模型、数据集、Flower 与 RKNN-Toolkit2 版本）。
3. [ ] 方案确认后，在 WSL2 建立隔离虚拟环境（训练环境 vs RKNN 转换环境）与共享接口配置 `configs/model_contract.yaml`。

### 远程窗口（`SSH: rk3588`）
1. [ ] 关联同一 GitHub 仓库并同步最新 `main`（使 `.agents/rules/project-rules.md` 与 `docs/PROJECT_STATE.md` 在板端生效）。
2. [ ] （只读可选）运行板载 `/rockchip-test/npu2/rknn_demo.sh` 做一次 NPU 硬件冒烟确认；插上 D435i 时做一次 `v4l2-ctl --list-devices` 记录 RGB 节点号。
3. [ ] 待本机敲定 `RKNN-Toolkit2` 版本与模型接口契约后，开始搭建 `edge/rk3588/` 最小 CMake + RKNN C++ 推理工程。

### 朋友端（GPU PC + Jetson）
1. [ ] 运行 `scripts/check_jetson_env.sh`，回传 `jetson_env_audit.md` 与训练电脑 GPU/OS/Python 信息。
2. [ ] 克隆同一 GitHub 仓库，准备参与 Phase 1 选型对齐与 Phase 3 Flower 联调。
