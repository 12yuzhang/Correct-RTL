# Correct

当前目录是主工程，聚焦 RTL 与仿真验证，不再保留旧的 Vivado / Procise 工程残留。

## 当前保留内容

- `rtl/`
  - `rot`、`yaw` 两条主线以及公共基础模块。
- `sim/`
  - testbench、仿真数据、Python 向量生成与对拍脚本。
- 顶层 `.do`
  - ModelSim 编译、回归、波形和批处理入口。
- `README.md` / `Log.md`
  - 记录当前目录边界、功能和进度。

## 功能主线

- `rot`
  - 入口模块为 `rot2d_top`，实现平面内 `+-2°` 旋转。
- `yaw`
  - 入口模块为 `yaw_warp_top` / `yaw_warp_fixed_top`，实现基于 3x3 单应矩阵的 `Ry(+-2°)` 透视 warp。
- `common`
  - 公共模块包括 `bilinear_core`、`border_mask_gen`、`sample_fetch`、`line_buffer_mgr`、`line_buffer_bank`、`line_buffer_port`。

## 仿真入口

- `compile.do` + `run.do`
  - `rot` 主线基础仿真。
- `compile_yaw.do` + `run_yaw.do`
  - `yaw` 主线基础仿真。
- `compile_yaw_pycmp.do` + `run_yaw_pycmp.do`
  - `yaw` 与 Python golden 的强耦合对拍。
- 其余 `run_wave_*.do`、`run_yaw_wave_*.do`
  - 用于不同粒度的波形观察。

## 当前边界

- 本目录只维护算法 RTL 与仿真验证链路。
- 旧的 `vivado/`、`procise/` 流程已移至 `../归档资料/Correct_旧流程/`。
- 需要查板级集成或官方工程时，优先去 `../Demo参考/` 对照。
