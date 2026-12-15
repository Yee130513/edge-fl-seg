# export/

模型导出、校验与量化工具链脚本（PyTorch → ONNX → RKNN FP16/INT8 量化与校准）。

- 维护窗口：**本机 WSL2 窗口**
- 导出产物（`.onnx` / `.rknn`）默认输出至 `export/out/`（已加入 `.gitignore`），通过 `scp` 同步至板端 `models/`。
