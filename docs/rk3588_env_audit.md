# LubanCat-4 (RK3588S) 只读环境摸底报告

- **摸底时间**：2026-12-14
- **摸底原则**：纯只读检查（未安装任何软件、未执行 `apt upgrade`、未修改内核/BSP/系统配置）
- **开发板型号**：`Embedfire LubanCat-4 V1`（Rockchip RK3588S）
- **操作系统**：Ubuntu 20.04.6 LTS (`aarch64`, Focal Fossa)
- **内核版本**：`Linux 5.10.160 #13 SMP Thu Oct 16 13:39:40 CST 2025 aarch64`（野火构建：`root@dev120.embedfire.local Thu Oct 16 15:27:00 CST 2025`）

---

## 1. 总览（状态速查表）

| 检查项 | 当前状态 | 关键版本 / 路径 | 备注与缺失项 |
| :--- | :---: | :--- | :--- |
| **硬件资源 (CPU/RAM/磁盘)** | 正常 | 8 核 (4×A55 + 4×A76) / 7.7 GiB RAM / 26 GiB 可用磁盘 | Swap 未开启 (`0 B`)；板载 64 GB eMMC 已用 55% |
| **基础编译与调试工具** | 齐全 | GCC/G++ `9.4.0`、CMake `3.16.3`、GDB `9.2`、Make `4.2.1` | 满足常规 C/C++ 本地编译与调试 |
| **Python 环境** | 基础可用 | Python `3.8.10`、pip `20.0.2`、OpenCV `4.2.0`、NumPy `1.17.4` | **缺失 `rknnlite` (`rknn-toolkit-lite2`)** |
| **RKNPU 内核驱动与设备节点** | 就绪 | 驱动 `0.9.8`；节点 `/dev/dri/card1`、`/dev/dri/renderD129` | 驱动版本较新；`cat` 未在 `render` 组（目前靠 ACL 授权，无头场景需留意） |
| **RKNN Runtime (`librknnrt.so`)** | 半就绪 | `/usr/lib/librknnrt.so`，版本 `1.6.0` | **缺失 C/C++ 头文件 (`rknn_api.h`)**；运行库版本 (`1.6.0`) 落后于驱动 (`0.9.8`) |
| **RGA (`librga`)** | 齐全 | 内核 `v1.2.27`；`librga2` `2.2.0-1`；IM2D API `1.10.0_[9]` | `/dev/rga`、`librga.so`、`/usr/include/rga/*.h`、`pkg-config` 齐备 |
| **MPP (`librockchip_mpp`)** | 齐全 | `librockchip-mpp1` `1.5.0-1`（`pkg-config` `1.3.8`） | `/dev/mpp_service`、`librockchip_mpp.so`、`/usr/include/rockchip/*.h` 及 demos 齐备 |
| **OpenCV** | 齐全 | C++ & Python 均为 `4.2.0` (`opencv4`) | Ubuntu 20.04 官方源版本，含 `libopencv-*-dev` 与 `python3-opencv` |
| **V4L2 工具与摄像头节点** | 工具就绪 / 无硬件节点 | `v4l-utils 1.18.0`（`v4l2-ctl`、`media-ctl`） | **无 `/dev/video0` 等采集节点和 `/dev/media*`**（当前未接 USB/MIPI 摄像头） |
| **野火 / Rockchip RKNN 示例** | 仅有黑盒测试脚本 | `/rockchip-test/npu2/`、`/usr/share/model/RK3588/` | **无野火或官方 RKNN C++/Python 源码示例目录** |

---

## 2. 详细检查结果

### 2.1 CPU / 内存 / 磁盘

- **板卡与 SoC 识别**：
  - `/proc/device-tree/model`：`Embedfire LubanCat-4 V1`
  - 架构：`aarch64`（ARMv8.2-A，Little Endian）
- **CPU（8 核三频率域异构架构）**：
  - `policy0`（CPU 0–3，CPU part `0xd05`，Cortex-A55 小核）：`408 MHz – 1800 MHz`
  - `policy4`（CPU 4–5，CPU part `0xd0b`，Cortex-A76 大核簇 1）：`408 MHz – 2256 MHz`
  - `policy6`（CPU 6–7，CPU part `0xd0b`，Cortex-A76 大核簇 2）：`408 MHz – 2304 MHz`
  - 缓存：L1d `256 KiB`、L1i `256 KiB`、L2 `1 MiB`、L3 `3 MiB`
  - 关键指令集扩展：`fp`, `asimd` (NEON), `fphp`, `asimdhp` (FP16), `asimddp` (DotProd), `aes`, `sha2`, `crc32`
- **内存 (`free -h`)**：
  - 总内存：`7.7 GiB`（8 GB 物理内存）
  - 已用：`1.1 GiB` | 空闲：`5.5 GiB` | Buff/Cache：`1.2 GiB` | **可用：`6.5 GiB`**
  - Swap：`0 B`（未配置交换空间；大型 C++ 编译如多核 `-j8` 链接时需注意内存峰值，建议控制在 `-j4` 左右）
- **磁盘 (`df -h` / `lsblk`)**：
  - 块设备：`mmcblk0`（`58.3 GiB` eMMC）
    - `mmcblk0p1` (`8M`)、`mmcblk0p2` (`128M`)、`mmcblk0p3` (`58.1G`，挂载为 `/`)
  - 根分区 `/`：总计 `58 GiB`，已用 `30 GiB`（`55%`），**剩余可用 `26 GiB`**。

---

### 2.2 开发工具链与 Python 环境

| 工具 | 路径 | 版本 |
| :--- | :--- | :--- |
| `gcc` | `/usr/bin/gcc` | `9.4.0` (`Ubuntu 9.4.0-1ubuntu1~20.04.3`) |
| `g++` | `/usr/bin/g++` | `9.4.0` (`Ubuntu 9.4.0-1ubuntu1~20.04.3`) |
| `cmake` | `/usr/bin/cmake` | `3.16.3` |
| `gdb` | `/usr/bin/gdb` | `9.2` (`Ubuntu 9.2-0ubuntu1~20.04.2`) |
| `make` | `/usr/bin/make` | `GNU Make 4.2.1` |
| `pkg-config` | `/usr/bin/pkg-config` | `0.29.1` |
| `python3` | `/usr/bin/python3` (-> `python3.8`) | `Python 3.8.10` |
| `pip3` | `/usr/bin/pip3` | `20.0.2` |

- **Python 已安装关键视觉/AI 包检查**：
  - `cv2`：`4.2.0` (`/usr/lib/python3/dist-packages/cv2.cpython-38-aarch64-linux-gnu.so`)
  - `numpy`：`1.17.4`
  - `rknnlite`：**未安装**
  - `rknn`：**未安装**
- **补充环境观察**：系统中已安装 ROS Noetic (`/opt/ros`)、Intel `librealsense2 2.50.0`、Ceres Solver 与 Glog (`/usr/local/lib`)，属于已有机器人/无人机开发基础的系统镜像。

---

### 2.3 RKNPU 内核驱动版本与设备节点

- **内核驱动版本**：`0.9.8`
  - `/sys/module/rknpu/version` 输出：`0.9.8`
  - `dmesg` 日志：`[drm] Initialized rknpu 0.9.8 20240828 for fdab0000.npu on minor 1`
  - IOMMU 状态：`RKNPU fdab0000.npu: RKNPU: rknpu iommu is enabled, using iommu mode`
  - 注：非 root 或未挂载 debugfs 时 `/sys/kernel/debug/rknpu/version` 不可直接读取，以上 sysfs 与 `dmesg` 已完整确认驱动版本。
- **设备节点（DRM 架构）**：
  - RK3588/RK3588S 的 RKNPU2 内核驱动注册在 Linux DRM 子系统下，**不存在 `/dev/rknpu`**，对应节点位于 `/dev/dri/`：
    - `/dev/dri/card1` -> `DRIVER=RKNPU`, `OF_FULLNAME=/npu@fdab0000`, `rockchip,rk3588-rknpu`（属主 `root:video`，带 ACL `user:cat:rw-`）
    - `/dev/dri/renderD129` -> `DRIVER=RKNPU`, `OF_FULLNAME=/npu@fdab0000`（属主 `root:render`，带 ACL `user:cat:rw-`）
    - （对照组：`/dev/dri/card0` 与 `/dev/dri/renderD128` 对应显示驱动 `rockchip-drm`）
  - DMA-BUF 内存堆：`/dev/dma_heap/system`、`/dev/dma_heap/cma` 等已就绪（`root:video`），支持零拷贝缓冲共享。
- **NPU 频率与功耗调度**：
  - 节点：`/sys/class/devfreq/fdab0000.npu`
  - 可用频点：`300 / 400 / 500 / 600 / 700 / 800 / 900 / 1000 MHz`
  - 当前频率：`1000 MHz`，调频策略：`rknpu_ondemand`
- **权限隐患提示**：
  - 当前用户 `cat` 所属组：`cat, dialout, sudo, audio, video`（**不在 `render` 组**）。
  - 目前图形桌面会话通过 `systemd-logind` ACL 动态赋予了 `cat` 对 `/dev/dri/renderD129` 的 `rw-` 权限，但若未来通过纯无头 SSH 或 `systemd` 服务运行 NPU 推理，可能出现 `Permission denied`，届时将 `cat` 加入 `render` 组或配置 udev 规则即可解决。

---

### 2.4 RKNN Runtime (`librknnrt.so`)

- **动态库**：**已安装**
  - 路径：`/usr/lib/librknnrt.so`（`/lib/librknnrt.so` 为同一路径软链，已登记在 `ldconfig -p` 中，文件大小 `5.6 MB`，编译日期 `2023-12-13`）
  - 版本字符串：`librknnrt version: 1.6.0 (9a7b5d24c@2023-12-13T17:31:11)`
- **预装辅助程序**：
  - `/usr/bin/rknn_server`（连板调试服务，当前未运行）
  - `/usr/bin/start_rknn.sh`、`/usr/bin/restart_rknn.sh`
  - `/usr/bin/rknn_common_test`（预编译的冒烟测试工具）
- **缺失项与版本风险**：
  1. **缺少 C/C++ 开发头文件**：`/usr/include`、`/usr/local/include` 下均无 `rknn_api.h`、`rknn_matmul_api.h` 等头文件，无法直接编译引用 RKNN C API 的源码。
  2. **缺少 Python 运行时**：未安装 `rknn-toolkit-lite2`（`rknnlite`）。
  3. **版本跨代风险（重要）**：内核驱动为 `0.9.8`（支持 RKNN-Toolkit2 `2.x`），但板载 `librknnrt.so` 为较老的 `1.6.0`。若在 PC 上用较新的 RKNN-Toolkit2 `2.x`（如 `2.0/2.1/2.2/2.3`）转换 `.rknn` 模型，直接用系统 `1.6.0` 运行时会因格式不兼容报错。建议项目工程内独立管理与 PC 端 Toolkit2 版本严格匹配的 `rknn_api.h` 和 `librknnrt.so`（通过 CMake `RPATH` 指向项目内 `third_party/rknn`，不污染系统库）。

---

### 2.5 RGA (`librga` 2D 硬件图像加速)

- **状态：已完整安装，可直接用于 C/C++ 开发**
- **内核驱动与硬件**：
  - 驱动版本：`rga: Module initialized. v1.2.27`
  - 硬件核心：`rga3_core0` (`hw_version: 3.0.76831`)、`rga3_core1` (`hw_version: 3.0.76831`)、`rga2` (`hw_version: 3.2.63318`)，均已完成 IOMMU 绑定。
  - 设备节点：`/dev/rga`（`crw-rw---- root:video`，用户 `cat` 可直接访问）。
- **用户态库与头文件**：
  - Debian 包：`librga2` (`2.2.0-1`)、`librga-dev` (`2.2.0-1`)
  - 动态库：`/usr/lib/aarch64-linux-gnu/librga.so` (-> `librga.so.2`)
  - 头文件：`/usr/include/rga/`，包含新版 IM2D 接口（`im2d.h`, `im2d.hpp`, `im2d_buffer.h`, `im2d_single.h` 等）及旧版 `RgaApi.h`
  - IM2D API 版本：`rga_api version 1.10.0_[9]`
  - `pkg-config`：`pkg-config --cflags --libs librga` -> `-I/usr/include/rga -lrga`（`--modversion` 返回 `2.1.0`）

---

### 2.6 MPP (`librockchip_mpp` 硬件视频编解码)

- **状态：已完整安装，可直接用于 C/C++ 开发**
- **内核驱动与设备节点**：
  - `mpp_service` 驱动正常探测，包含 `vdpu2`、`vepu2`、多核 `jpege-core` 等硬编解码单元。
  - 设备节点：`/dev/mpp_service`（`crw-rw---- root:video`，用户 `cat` 可直接访问）。
- **用户态库与头文件**：
  - Debian 包：`librockchip-mpp1` (`1.5.0-1`)、`librockchip-mpp-dev` (`1.5.0-1`)、`librockchip-vpu0` (`1.5.0-1`)、`rockchip-mpp-demos` (`1.5.0-1`)、`gstreamer1.0-rockchip1`、`libv4l-rkmpp`
  - 动态库：`/usr/lib/aarch64-linux-gnu/librockchip_mpp.so` (-> `librockchip_mpp.so.1`)
  - 头文件：`/usr/include/rockchip/`（`rk_mpi.h`、`mpp_buffer.h`、`mpp_frame.h`、`mpp_packet.h` 等共 23 个头文件）
  - `pkg-config`：`rockchip_mpp`（`--modversion` 为 `1.3.8`，`--libs` 为 `-lrockchip_mpp`）
  - 预装命令行测试程序：`/usr/bin/mpi_dec_test`、`/usr/bin/mpi_enc_test`、`/usr/bin/mpp_info_test` 等。

---

### 2.7 OpenCV

- **状态：C++ 开发包与 Python 绑定均已安装**
- **版本**：`4.2.0`（Ubuntu 20.04 官方源 `4.2.0+dfsg-5`）
- **C++ 开发环境**：
  - 头文件：`/usr/include/opencv4/opencv2/opencv.hpp`
  - 动态库/静态库：`/usr/lib/aarch64-linux-gnu/libopencv_*.so.4.2.0`（含 contrib 模块）
  - `pkg-config`：`opencv4` 可用（`-I/usr/include/opencv4/opencv -I/usr/include/opencv4`）
- **Python 环境**：`python3-opencv` 已安装，`import cv2` 正常返回 `4.2.0`。
- **说明**：4.2.0 满足图像编解码、后处理、掩码叠加与可视化需求；在 RK3588S 工程中，缩放/色彩空间转换应优先交给 RGA 硬件完成，推理交给 NPU，OpenCV 主要承担读写与后处理逻辑。

---

### 2.8 V4L2 工具与摄像头节点 (`/dev/video*`)

- **软件工具与驱动：已就绪**
  - 已安装 `v4l-utils 1.18.0-2build1`（提供 `/usr/bin/v4l2-ctl`、`/usr/bin/media-ctl`）、`qv4l2`、`uvcdynctrl`、`libv4l-dev`、`camera-engine-rkaiq 5.0x1.3`。
  - 内核 `videodev`（V4L2 核心）与 `uvcvideo`（USB 免驱摄像头）驱动已注册。
- **硬件节点：当前无可用摄像头采集节点**
  - `/dev/video*` 下仅见 `/dev/video-dec0` 和 `/dev/video-enc0`（为 `libv4l-rkmpp` 提供的硬件编解码 V4L2 封装占位文件，**并非摄像头**）。
  - **不存在** `/dev/video0` 等摄像头采集节点，也**不存在** `/dev/media*` 媒体控制器拓扑节点。
  - `v4l2-ctl --list-devices` 返回 `Cannot open device /dev/video0, exiting.`。
  - `lsusb` 未检测到 USB 摄像头（仅见 USB Hub 与 Realtek `0bda:b85b` 无线模块）；`dmesg` 中未出现 MIPI CSI 传感器探测日志。
  - **结论**：若后续使用 USB 摄像头，插入后一般会自动出现 `/dev/video0`；若使用 MIPI CSI 摄像头（如 OV5695/IMX415 等），需确认排线连接并检查 `/boot` 设备树插件（dtoverlay）是否已启用对应摄像头。

---

### 2.9 野火 / Rockchip RKNN 示例目录

- **系统已自带的测试资源（无源码，仅脚本+预编译程序）**：
  - `/rockchip-test/npu2/`：Rockchip 板级测试脚本（`rknn_demo.sh`、`npu_test.sh`、`npu_stress_test.sh`、`npu_freq_scaling.sh`）
    - 其中 `rknn_demo.sh` 调用 `/usr/bin/rknn_common_test /usr/share/model/RK3588/mobilenet_v1.rknn /usr/share/model/dog_224x224.jpg 10`
  - `/usr/share/model/`：内置 `RK3588/mobilenet_v1.rknn`、`dog_224x224.jpg`、`cat_224x224.jpg`
  - `/rockchip-test/camera/`、`/rockchip-test/video/` 及 `/usr/local/test.mp4`：多媒体与相机测试脚本/素材
  - 注：`/usr/share/npu_fw/` 与 `/usr/share/npu_fw_pcie/` 为旧平台 RK3399Pro 镜像残留，RK3588S 不会用到。
- **缺失项**：
  - `/home/cat`、`/opt`、`/usr/local`、`/usr/share` 中**均未发现**野火官方 RKNN 示例源码仓库（如 `lubancat_ai_manual_code`）或 Rockchip 官方 `rknpu2` / `rknn_model_zoo` C++/Python 示例源码目录。

---

## 3. 缺失项清单与下一步开发建议（不改动系统前提下）

1. **缺失 `rknn_api.h` 且系统 `librknnrt.so` 版本偏旧 (`1.6.0`)**
   - **建议**：在自己的工程目录（如本项目 `third_party/rknpu2/`）中放置与 PC 端模型转换工具（RKNN-Toolkit2）**版本完全一致**的 `rknn_api.h` 和 `librknnrt.so`，通过 CMake 的 `RPATH` 优先链接工程自带的 `librknnrt.so`，这样无需覆盖系统 `/usr/lib/librknnrt.so`，既安全又避免版本冲突。
2. **缺失 Python `rknnlite`（仅当需要用 Python 做快速原型验证时）**
   - **建议**：若仅做 C++ 工程部署可不装；若想在板端用 Python 跑分割模型原型，可在独立虚拟环境（`venv`）中安装对应 Python 3.8 + aarch64 的 `rknn_toolkit_lite2` wheel 包，不污染系统 Python。
3. **无现成 RKNN 源码示例目录**
   - **建议**：后续从 Rockchip 官方 `rknn_model_zoo` 或野火 `lubancat_ai_manual_code` 获取参考代码作为对照，同时用系统自带的 `/rockchip-test/npu2/rknn_demo.sh`（只读测试）即可随时验证 NPU 硬件通路是否健康。
4. **当前无摄像头 `/dev/video0` 节点**
   - **建议**：初期开发与压测完全可以先基于本地图片或 `/usr/local/test.mp4`（结合 MPP 硬解 + RGA 缩放 + NPU 推理）跑通离线流水线；等硬件摄像头接入（USB UVC 或开启 MIPI dtoverlay）后再无缝切入 V4L2 实时采集。
5. **`render` 组权限留意**
   - **建议**：桌面登录态下 `cat` 靠 ACL 可直接访问 `/dev/dri/renderD129`；如果以后要在纯 SSH 或开机自启服务中跑 NPU，记得确认用户权限或加入 `render` 组。
