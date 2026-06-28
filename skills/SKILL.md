---
name: bambu-studio-toolkit
description: 拓竹切片软件（Bambu Studio）资料库、源码导航与后处理脚本开发助手。功能：1)快速定位 BambuStudio 官方仓库/文档/编译指南；2)后处理脚本规则与踩坑知识库；3)按命名规则生成后处理脚本项目三件套(.py/.bat/.md)含覆盖式日志。触发词："拓竹"、"bambu"、"bambulab"、"bambu studio"、"切片软件"、"后处理"、"post-process"、"infill"、"填充"、"modifier"、"修改器"、"流量"、"挤出流量"、"flow_ratio"、"orca slicer"、"prusaslicer"、"G-code"、".3mf"。
version: "0.3.0"
author: "CodeBuddy AI"
created: "2026-06-24"
updated: "2026-06-24"
---

# Bambu Studio Toolkit

拓竹切片软件（Bambu Studio）的资料库索引、源码导航、后处理脚本开发 Skill。

## 何时激活

- 用户提到拓竹 / Bambu / Bambu Studio / 切片软件相关任务
- 需要查找 BambuStudio 源码、文档、编译方法
- 涉及填充(infill)、修改器(modifier)、流量(flow)、G-code 的修改或扩展
- **需要开发后处理脚本**（post-process script）
- 需要对比 OrcaSlicer / PrusaSlicer 的实现
- 用户提到"阿基米德螺旋填充"、"流量渐变"等切片功能自定义需求

## 路径说明

> `<skill-directory>` 指本 Skill 所在目录。自带参考资料与模板：
>
> | 文件 | 用途 |
> |------|------|
> | `references/repositories.md` | 资料库完整索引（任务1） |
> | `references/codebase-map.md` | 源码结构地图（任务2） |
> | `references/postprocessing-rules.md` | 后处理脚本规则（任务3） |
> | `references/pitfalls.md` | 踩坑合集（任务3） |
> | `templates/postprocess.py.tpl` | Python 脚本模板（任务4） |
> | `templates/postprocess.bat.tpl` | bat 模板（任务4） |
> | `templates/README.md.tpl` | 使用说明模板（任务4） |

---

## 任务 1：快速找到资料库 / 文档

**第一步永远是查阅资料库索引**，不要凭记忆给出仓库地址（地址可能变动）。

1. 读取 `<skill-directory>/references/repositories.md`，按需求定位：
   - 要源码 → `bambulab/BambuStudio`
   - 要下载 → 官方下载页（国际/中国）
   - 要编译 → Wiki 编译指南
   - 要交叉参考 → OrcaSlicer / PrusaSlicer
2. 给出准确链接，必要时附上克隆命令。

> **速查表**（详见 repositories.md）：
> | 需求 | 地址 |
> |------|------|
> | 源码本体 | https://github.com/bambulab/BambuStudio |
> | Wiki/编译 | https://github.com/bambulab/BambuStudio/wiki |
> | Releases | https://github.com/bambulab/BambuStudio/releases |
> | 下载(国际) | https://bambulab.com/en/download/studio |
> | 下载(中国) | https://bambulab.cn/zh-cn/download/studio |
> | OrcaSlicer | https://github.com/SoftFever/OrcaSlicer |
> | PrusaSlicer(上游) | https://github.com/prusa3d/PrusaSlicer |

---

## 任务 2：定位源码实现

当用户要修改/扩展切片功能（如自定义填充、修改器、流量控制）：

1. 读取 `<skill-directory>/references/codebase-map.md`，按功能定位文件：
   - 填充 → `src/libslic3r/Fill/`
   - 修改器 → `Model.cpp`（ModelVolumeType）+ `PrintObject.cpp`
   - 流量 → `Flow.cpp` + `GCode.cpp` + `PrintConfig.cpp`
   - G-code → `src/libslic3r/GCode.cpp` + `GCodeWriter.cpp`
2. GitHub 代码搜索验证：`repo:bambulab/BambuStudio <关键词>`
3. **交叉参考**：BambuStudio / OrcaSlicer / PrusaSlicer 三者 `src/libslic3r/` 结构高度相似，找不到时去另两个搜。

---

## 任务 3：后处理脚本规则查询（需求2）

当用户问后处理脚本怎么写、怎么配置、遇到闪退等问题：

1. **先读 `<skill-directory>/references/postprocessing-rules.md`**——含 G-code 结构、调用机制、.bat 规则、命名规则、日志规则、G-code 修改安全规则。
2. **遇到闪退/异常再读 `<skill-directory>/references/pitfalls.md`**——11 个坑按严重程度排序，含闪退排查决策树。

> **核心规则速记**（细节必查 rules 和 pitfalls）：
> - `.py` 不能直接填后处理字段，必须 `.bat` 中转
> - 后处理字段路径**必须用正斜杠 `/`**（反斜杠触发转义损坏）
> - `.bat` 里**绝不能有 `pause`**（同步阻塞会卡死 BambuStudio）
> - 只改 `EXECUTABLE_BLOCK` 内的**走线行 E 值**，不改进料/回缩/WIPE 行
> - 置零用 `E0`，**不删除 E 参数**
> - 数字无前导零：`Z.2` / `E.4` / `E-.38`

---

## 任务 4：生成后处理脚本项目三件套（需求3、4、5）

当用户要开发一个新的后处理脚本：生成一个文件夹，内含 `.py` + `.bat` + `.md` 三件套。

### 4.1 命名规则（需求5）

```
<project_name>/
├── <project_name>.py     ← 主脚本
├── <project_name>.bat    ← 调用器（同名同目录）
├── <project_name>.md     ← 使用说明
└── <project_name>.log    ← 运行日志（脚本自动生成，覆盖式）
```

- `<project_name>` 小写+下划线，如 `remove_bottom_spiral_islands`
- 四个文件**同名**，仅扩展名不同
- `.bat` 用 `%~dp0` 定位同目录 `.py`，绝不硬编码路径

**参数传递链（.3mf → .py）**：
```
.3mf → BambuStudio切片 → gcode
     → 后处理字段: D:/path/<project_name>.bat <参数>
     → .bat 用 %* 透传 + BambuStudio自动追加gcode路径
     → .py: sys.argv[-1]=gcode路径, sys.argv[1:-1]=用户参数
```
> 参数不写死在脚本里，换 .3mf 时只改后处理字段的数字。

### 4.2 生成流程

**Step 1**：读取三个模板：
```bash
cat <skill-directory>/templates/postprocess.py.tpl
cat <skill-directory>/templates/postprocess.bat.tpl
cat <skill-directory>/templates/README.md.tpl
```

**Step 2**：在用户工作目录创建项目文件夹：
```bash
mkdir -p <output_dir>/<project_name>
```

**Step 3**：生成 `.py`——基于模板，替换所有 `<PROJECT_NAME>` 占位符，并在 `process_gcode()` 的 `TODO` 处实现具体逻辑。必须保留：
- Tee 日志类（覆盖式，需求4）
- `find_executable_block` / `split_layers` / `parse_layer_spec` / `is_extrusion_move` 工具函数
- gcode 路径自动识别逻辑
- dry-run 支持
- 幂等性

**Step 4**：生成 `.bat`——替换 `<PROJECT_NAME>`，**转换为 CRLF 行尾**（Windows 兼容）：
```bash
# 生成后转 CRLF
sed -i 's/$/\r/' <output_dir>/<project_name>/<project_name>.bat
```
检查 `.bat` 内容：无 `pause`、用 `%~dp0`、`%*` 透传。

**Step 5**：生成 `.md`——基于模板填写功能说明、参数说明、配置示例、调试方法。

**Step 6**：验证三件套齐全：
```bash
ls -la <output_dir>/<project_name>/
# 应有: .py  .bat  .md
```

### 4.3 日志规则（需求4）

脚本运行后在同目录生成 `<project_name>.log`，**覆盖式**（`open(path, 'w')`，非 `'a'`）。数据量大也不累积，每次运行只保留本次结果。模板中 `Tee` 类同时输出到控制台和文件。

### 4.4 G-code 修改安全检查清单

生成脚本后，确认 `process_gcode()` 遵守：

| 检查项 | 要求 |
|--------|------|
| 只处理 EXECUTABLE_BLOCK | `find_executable_block` 定位后才操作 |
| 只改走线行 | `is_extrusion_move`：G0/G1 + 有XY + E>0 |
| 不改进料/回缩/WIPE行 | 纯E行、E<0、WIPE段内一律跳过 |
| 置零不删除 | `E.4`→`E0`，非删除E |
| 幂等 | 重复运行0修改 |

---

## 常见场景

### 场景 A：自定义填充图案（如"阿基米德螺旋填充"）

这是**改切片软件源码**的路线（非后处理）：
1. 查 `codebase-map.md` 填充章节，参考 `FillRectilinear.cpp` 骨架。
2. 新建 `FillArchimedean.cpp/.hpp`，继承 `Fill`，实现 `fill_surface()`。
3. 在 `Fill.cpp` 工厂注册，`PrintConfig.cpp` 的 `infill_pattern` 枚举加选项。
4. 交叉参考 OrcaSlicer。

### 场景 B：流量渐变（后处理路线）

用后处理脚本逐层/逐段调整 E 值（不改源码）：
1. 走**任务4**生成三件套。
2. `process_gcode()` 中：按层切分 → 识别走线行 → 按层号/位置计算流量系数 → 修改走线行 E 值。
3. 严守安全规则：只改走线行，E0 不删除。

### 场景 C：清除底层短线（已有实战项目）

`remove_bottom_spiral_islands.py` 的完整经验已沉淀在 `postprocessing-rules.md` 和 `pitfalls.md`，直接参考。

---

## 参考资料维护

- 资料库地址可能变动，**优先以 repositories.md 为准**；发现失效即更新。
- 源码结构基于 PrusaSlicer 架构，大版本重构时需对照最新仓库校验 codebase-map.md。
- **每次完成后处理脚本任务，把新踩的坑补进 pitfalls.md**，把验证过的规则补进 postprocessing-rules.md。

## 注意事项

1. **地址准确性**：给仓库/文档链接前先查 repositories.md，不要凭记忆。
2. **交叉参考**：BambuStudio / OrcaSlicer / PrusaSlicer 三兄弟经常互相移植功能，定位问题要交叉看。
3. **AGPLv3 协议**：BambuStudio 采用 AGPLv3，网络服务也需开源，二次开发分发需注意合规。
4. **后处理安全**：生成后处理脚本必须遵守 `postprocessing-rules.md` 的安全规则，否则会导致 BambuStudio 闪退。
