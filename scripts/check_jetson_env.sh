#!/usr/bin/env bash
# ==============================================================================
# Jetson 只读环境摸底脚本 (edge-fl-seg 项目)
#
# 用途：只读采集 Jetson 的硬件型号、JetPack/L4T、CUDA/cuDNN/TensorRT、
#       C++ 构建工具、OpenCV/GStreamer/摄像头、Python/PyTorch、网络与功耗工具，
#       生成一份可直接发给队友对齐环境的 Markdown 审计报告。
#
# 安全承诺：本脚本完全只读，不安装任何软件、不执行 apt upgrade、不改动系统配置。
#
# 用法：
#   chmod +x check_jetson_env.sh
#   ./check_jetson_env.sh
#   # 或指定输出路径：
#   ./check_jetson_env.sh docs/jetson_env_audit.md
# ==============================================================================

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_OUT="jetson_env_audit.md"
if [ -d "${SCRIPT_DIR}/../docs" ]; then
    DEFAULT_OUT="${SCRIPT_DIR}/../docs/jetson_env_audit.md"
fi
OUT_FILE="${1:-$DEFAULT_OUT}"

mkdir -p "$(dirname "$OUT_FILE")"

run_cmd() {
    local title="$1"
    shift
    echo "### ${title}" >> "$OUT_FILE"
    echo '```text' >> "$OUT_FILE"
    if output=$("$@" 2>&1); then
        if [ -n "$output" ]; then
            echo "$output" >> "$OUT_FILE"
        else
            echo "(无输出)" >> "$OUT_FILE"
        fi
    else
        if [ -n "$output" ]; then
            echo "$output" >> "$OUT_FILE"
        fi
        echo "[exit code: $?]" >> "$OUT_FILE"
    fi
    echo '```' >> "$OUT_FILE"
    echo "" >> "$OUT_FILE"
}

run_shell() {
    local title="$1"
    local cmd="$2"
    echo "### ${title}" >> "$OUT_FILE"
    echo '```text' >> "$OUT_FILE"
    local output
    output=$(bash -c "$cmd" 2>&1)
    local rc=$?
    if [ -n "$output" ]; then
        echo "$output" >> "$OUT_FILE"
    else
        echo "(无输出)" >> "$OUT_FILE"
    fi
    if [ $rc -ne 0 ]; then
        echo "[exit code: $rc]" >> "$OUT_FILE"
    fi
    echo '```' >> "$OUT_FILE"
    echo "" >> "$OUT_FILE"
}

echo "[edge-fl-seg] 正在只读采集 Jetson 环境信息，请稍候..."

cat > "$OUT_FILE" <<EOF
# Jetson 环境审计报告（只读自动采集）

- **采集时间**：$(date '+%Y-%m-%d %H:%M:%S %Z')
- **主机名 / 用户**：$(hostname) / $(whoami)
- **采集方式**：\`check_jetson_env.sh\`（纯只读检查，未修改任何系统状态）

---

## 1. 设备型号、系统与内核

EOF

run_shell "设备树型号 (/proc/device-tree/model)" "cat /proc/device-tree/model 2>/dev/null | tr '\0' '\n' || echo '未找到 /proc/device-tree/model'"
run_shell "操作系统 (/etc/os-release)" "cat /etc/os-release 2>/dev/null || echo '未找到 /etc/os-release'"
run_cmd "内核与架构 (uname -a)" uname -a
run_shell "glibc 版本" "ldd --version 2>/dev/null | head -n 2"
run_shell "L4T 版本 (/etc/nv_tegra_release)" "cat /etc/nv_tegra_release 2>/dev/null || echo '未找到 /etc/nv_tegra_release'"
run_shell "JetPack / NVIDIA L4T 包信息" "dpkg-query -W -f='\${Package}\t\${Version}\n' nvidia-jetpack nvidia-l4t-core nvidia-l4t-cuda nvidia-l4t-tensorrt 2>/dev/null || true"

cat >> "$OUT_FILE" <<'EOF'
---

## 2. CPU、内存、磁盘与功耗模式

EOF

run_shell "CPU 信息 (lscpu 摘要)" "lscpu | grep -E 'Architecture|Model name|CPU\(s\)|Thread|Core|Socket|MHz' || lscpu"
run_cmd "内存与 Swap (free -h)" free -h
run_cmd "磁盘空间 (df -h)" df -h
run_shell "功耗模式与时钟工具 (nvpmodel / tegrastats / jtop)" "
which nvpmodel && (nvpmodel -q 2>&1 || echo '提示：nvpmodel -q 可能需要 sudo 权限') || echo '未找到 nvpmodel'
echo '---'
which tegrastats && echo \"tegrastats: \$(which tegrastats)\" || echo '未找到 tegrastats'
which jtop && echo \"jtop: \$(which jtop)\" || echo '未找到 jtop (jetson-stats)'
"

cat >> "$OUT_FILE" <<'EOF'
---

## 3. CUDA / cuDNN / TensorRT

EOF

run_shell "CUDA 安装目录与 nvcc" "
ls -ld /usr/local/cuda* 2>/dev/null || echo '未发现 /usr/local/cuda*'
echo '---'
if command -v nvcc >/dev/null 2>&1; then
    nvcc --version
elif [ -x /usr/local/cuda/bin/nvcc ]; then
    /usr/local/cuda/bin/nvcc --version
else
    echo '未找到 nvcc'
fi
"

run_shell "TensorRT 与 trtexec" "
TRTEXEC=''
if command -v trtexec >/dev/null 2>&1; then
    TRTEXEC=\"\$(command -v trtexec)\"
elif [ -x /usr/src/tensorrt/bin/trtexec ]; then
    TRTEXEC='/usr/src/tensorrt/bin/trtexec'
fi
if [ -n \"\$TRTEXEC\" ]; then
    echo \"trtexec 路径: \$TRTEXEC\"
    \"\$TRTEXEC\" --help 2>&1 | head -n 5
else
    echo '未找到 trtexec'
fi
echo '--- dpkg tensorrt / cudnn ---'
dpkg -l 2>/dev/null | grep -iE 'tensorrt|nvinfer|cudnn|cuda-toolkit' | awk '{print \$2, \$3}' || echo '无匹配 dpkg 记录'
"

cat >> "$OUT_FILE" <<'EOF'
---

## 4. C++ 编译链与视觉 / 摄像头栈

EOF

run_shell "GCC / G++ / CMake / GDB / Git" "
for bin in gcc g++ cmake make ninja gdb pkg-config git docker; do
    if command -v \"\$bin\" >/dev/null 2>&1; then
        ver=\$("\$bin" --version 2>&1 | head -n 1)
        echo \"\$bin: \$ver\"
    else
        echo \"\$bin: NOT INSTALLED\"
    fi
done
"

run_shell "OpenCV / GStreamer / V4L2 与摄像头节点" "
pkg-config --modversion opencv4 2>/dev/null && echo 'opencv4 (pkg-config) 已就绪' || pkg-config --modversion opencv 2>/dev/null || echo 'pkg-config 未检测到 OpenCV'
echo '--- GStreamer ---'
gst-launch-1.0 --version 2>/dev/null | head -n 2 || echo '未安装 gst-launch-1.0'
echo '--- /dev/video* ---'
ls -l /dev/video* 2>/dev/null || echo '未检测到 /dev/video* 设备节点'
echo '--- v4l2-ctl ---'
if command -v v4l2-ctl >/dev/null 2>&1; then
    v4l2-ctl --list-devices 2>&1 || true
else
    echo '未安装 v4l2-ctl (v4l-utils)'
fi
"

cat >> "$OUT_FILE" <<'EOF'
---

## 5. Python 与 AI 依赖（只读导入探测）

EOF

run_shell "Python / Conda / 虚拟环境与关键包" "
which python3 && python3 --version || echo '未找到 python3'
which pip3 && pip3 --version || echo '未找到 pip3'
which conda && conda --version && conda env list || echo '未检测到 conda'
echo '--- Python 关键库导入检查 ---'
python3 - <<'PYEOF'
mods = [
    'numpy', 'cv2', 'torch', 'torchvision', 'onnx',
    'onnxruntime', 'tensorrt', 'pycuda', 'flwr'
]
for m in mods:
    try:
        mod = __import__(m)
        ver = getattr(mod, '__version__', 'installed (no __version__)')
        extra = ''
        if m == 'torch':
            extra = f' | cuda_available={mod.cuda.is_available()} | cuda_ver={mod.version.cuda}'
        print(f'{m}: {ver}{extra}')
    except Exception as e:
        print(f'{m}: NOT AVAILABLE ({type(e).__name__}: {e})')
PYEOF
"

cat >> "$OUT_FILE" <<'EOF'
---

## 6. 网络与异地组网工具

EOF

run_shell "网卡 IP 与组网工具 (Tailscale / WireGuard)" "
ip -br a 2>/dev/null || ifconfig 2>/dev/null || true
echo '---'
which tailscale && tailscale version 2>/dev/null | head -n 1 || echo '未安装 tailscale'
which wg && wg --version 2>/dev/null || echo '未安装 wireguard-tools'
"

echo "=============================================================================="
echo "[完成] Jetson 只读环境报告已生成：$OUT_FILE"
echo "请将该文件发送给队友，并顺便补充你用于训练的 GPU 电脑的："
echo "  1) 操作系统（Windows / Ubuntu / WSL2）"
echo "  2) nvidia-smi 显卡型号与显存"
echo "  3) Python / PyTorch / CUDA 版本"
echo "=============================================================================="
