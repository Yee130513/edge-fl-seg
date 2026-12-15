# edge/rk3588/

野火 LubanCat-4 V1（RK3588S）板端原生 C++ / CMake 实时语义分割推理工程（V4L2 / MPP / RGA / RKNN Runtime / 多线程流水线 / 低功耗压测）。

- 维护窗口：**远程 `SSH: rk3588` 窗口**
- 第三方 RKNN 头文件与同版本 `librknnrt.so` 建议按项目隔离管理（通过 CMake `RPATH` 链接，不覆盖系统 `/usr/lib/librknnrt.so`）。
