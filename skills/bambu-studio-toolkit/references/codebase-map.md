# BambuStudio 源码结构地图

> 本文件帮助快速定位 BambuStudio 仓库中与**填充（infill）、修改器（modifier）、流量（flow）、G-code** 相关的代码。
> 目录结构基于 PrusaSlicer 架构，BambuStudio / OrcaSlicer / PrusaSlicer 三者高度相似，可交叉参考。

## 一、顶层目录速览

```
BambuStudio/
├── src/                 # ⭐ 核心源代码
│   ├── libslic3r/       # ⭐ 切片核心库（算法、数据结构，无 UI）
│   ├── slic3r/          # GUI 层
│   │   └── GUI/         # 界面、参数面板、对象管理
│   └── ...
├── bbs_test_tools/      # 测试工具（含 GCodeChecker）
├── resources/           # 资源（预设、翻译、图标）
├── doc/                 # 开发文档
├── tests/               # 测试用例
├── CMakeLists.txt       # 构建主配置
└── version.inc          # 版本号
```

## 二、按功能定位代码

### 1. 填充（Infill）

填充算法实现集中在 `src/libslic3r/Fill/`，每个文件对应一种填充图案。

| 关注点 | 文件 / 位置 | 关键词 |
|--------|------------|--------|
| 填充基类与调度 | `src/libslic3r/Fill/Fill.cpp` / `Fill.hpp` | `Fill`, `Filler`, `fill_surface` |
| 直线填充（网格/直线） | `src/libslic3r/Fill/FillRectilinear.cpp` | `FillRectilinear`, `FillGrid` |
| 蜂窝/六边形 | `src/libslic3r/Fill/FillHoneycomb.cpp` | `FillHoneycomb` |
| 三维蜂窝 | `src/libslic3r/Fill/Fill3DHoneycomb.cpp` | `Fill3DHoneycomb` |
| 同心填充 | `src/libslic3r/Fill/FillConcentric.cpp` | `FillConcentric` |
| 吉尔伯特曲线 | `src/libslic3r/Fill/FillGyroid.cpp` | `FillGyroid` |
| 自适应填充 | `src/libslic3r/Fill/FillAdaptive.cpp` | `FillAdaptive` |
| 闪电填充 | `src/libslic3r/Fill/FillLightning.cpp` | `FillLightning` |
| 填充参数定义 | `src/libslic3r/PrintConfig.cpp` | `infill_density`, `infill_pattern`, `infill_every_layers` |
| 填充 UI | `src/slic3r/GUI/`（参数面板） | `infill` |

> **自定义填充图案**（如"阿基米德螺旋填充"类需求）：通常需新增 `FillXxx.cpp/.hpp`，在 `Fill.cpp` 的工厂方法中注册，并在 `PrintConfig.cpp` 的 `infill_pattern` 枚举中添加选项。参考已有 `FillRectilinear` 的实现骨架。

### 2. 修改器（Modifier）

Bambu Studio 的"修改器"本质是 **Global/Object/Part 三级参数体系**：在一个对象上叠加"零件（Part）"作为修改器，该 Part 覆盖的区域使用 Part 级参数。

| 关注点 | 文件 / 位置 | 关键词 |
|--------|------------|--------|
| 对象/零件模型 | `src/libslic3r/Model.cpp` / `Model.hpp` | `ModelObject`, `ModelVolume`, `ModelInstance` |
| Volume 类型（含 modifier） | `Model.hpp` | `ModelVolumeType`, `PARAMETER_MODIFIER` |
| 层高范围（修改器常见用法） | `src/libslic3r/Print.cpp` | `layer_height_ranges`, `adaptive_layer_height` |
| 参数继承与合并 | `src/libslic3r/PrintConfig.cpp` / `PrintObject.cpp` | `ObjectConfig`, `PartConfig`, `config_overrides` |
| 修改器 UI（添加/编辑） | `src/slic3r/GUI/`（对象列表、参数面板） | `add_modifier`, `PARAMETER_MODIFIER`, `ObjectList` |
| 区域参数应用 | `src/libslic3r/PrintObject.cpp` | `apply_modifier`, `slice` |

> **自定义修改器**（如"流量渐变修改器"类需求）：核心是在切片时按区域/层应用不同参数。入口在 `PrintObject.cpp` 的切片流程，配合 `ModelVolumeType::PARAMETER_MODIFIER`。若要做"渐变"（非阶梯式），需关注 `layer_height_ranges` 与逐层参数插值逻辑。

### 3. 流量（Flow / Extrusion）

| 关注点 | 文件 / 位置 | 关键词 |
|--------|------------|--------|
| Flow 计算 | `src/libslic3r/Flow.cpp` / `Flow.hpp` | `Flow`, `flow_width`, `spacing` |
| 挤出量/线宽参数 | `src/libslic3r/PrintConfig.cpp` | `line_width`, `extrusion_multiplier`, `flow_ratio` |
| G-code 挤出（E 值） | `src/libslic3r/GCode.cpp` | `extrude`, `E`, `flow`, `_extrude` |
| 流量渐变/动态 | `src/libslic3r/GCode.cpp` | `flow`, `extrusion_multiplier` 逐层应用 |
| 耗材参数 | `src/libslic3r/PrintConfig.cpp` | `filament_flow_ratio`, `extrusion_multiplier` |

> **流量渐变**：Bambu Studio 原生支持逐层修改 `extrusion_multiplier`。若要实现空间渐变（同一层内流量变化），通常需在 G-code 后处理或扩展 `GCode.cpp` 的挤出逻辑。OrcaSlicer 有更多相关实验性功能可参考。

### 4. G-code 生成与查看

| 关注点 | 文件 / 位置 | 关键词 |
|--------|------------|--------|
| G-code 生成核心 | `src/libslic3r/GCode.cpp` / `GCode.hpp` | `GCode`, `GCodeWriter`, `do_export` |
| G-code 写入器 | `src/libslic3r/GCodeWriter.cpp` | `GCodeWriter`, `G2`, `G3`, `arc` |
| 圆弧路径（G2/G3） | `src/libslic3r/GCode.cpp` | `arc`, `G2`, `G3`, `ArcFitting` |
| G-code 查看器 | `src/slic3r/GUI/GCodeViewer/` | `GCodeViewer` |
| G-code 校验工具 | `bbs_test_tools/GCodeChecker.cpp` | `GCodeChecker`（注意 2025-12 有 Revert 历史） |
| 后处理脚本 | `src/libslic3r/GCode.cpp` | `post_process`, `custom_gcode` |

## 三、通用查找方法

| 方法 | 操作 |
|------|------|
| GitHub 文件查找 | 仓库页按 `T`，输入文件名 |
| GitHub 代码搜索 | `https://github.com/search?q=repo%3Abambulab%2FBambuStudio+<词>&type=code` |
| 本地 grep（已克隆） | `rg -n "关键词" src/` |
| 提交历史 | https://github.com/bambulab/BambuStudio/commits/master/ |
| Issue 讨论 | https://github.com/bambulab/BambuStudio/issues?q=<词> |
| 交叉参考 OrcaSlicer | 同名文件在 https://github.com/SoftFever/OrcaSlicer 搜索 |
| 交叉参考 PrusaSlicer | https://github.com/prusa3d/PrusaSlicer |

## 四、构建与调试

| 平台 | 脚本 | 备注 |
|------|------|------|
| Windows | `build_win.bat` | VS 2026 |
| macOS | `BuildMac.sh` | Mac 15 |
| Linux | `BuildLinux.sh` / `BuildFedora.sh` | Ubuntu / Fedora AppImage |
| Docker | `Dockerfile` / `BuildDocker.sh` | Ubuntu 24.04 基础镜像 |

详细编译步骤见 [Wiki 编译指南](https://github.com/bambulab/BambuStudio/wiki)。
