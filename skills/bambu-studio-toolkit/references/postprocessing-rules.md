# BambuStudio 后处理脚本规则

> 本文件是 BambuStudio 后处理脚本的**开发规范**，整合自两个实战项目的完整经验。
> 编写/生成任何后处理脚本前必读。踩坑细节见 `pitfalls.md`。

---

## 1. G-code 文件结构

### 1.1 三大块

```
; HEADER_BLOCK_START        ← 文件头（版本、时间、耗材统计）
; HEADER_BLOCK_END

; CONFIG_BLOCK_START        ← 切片配置（所有参数键值对）
; CONFIG_BLOCK_END

; EXECUTABLE_BLOCK_START    ← 实际打印 G-code（后处理脚本只改这部分）
...
; EXECUTABLE_BLOCK_END
```

> **铁律**：后处理脚本**只修改 EXECUTABLE_BLOCK 内的内容**。CONFIG 块含大量模板字符串（如 `change_filament_gcode`、`machine_end_gcode`），里面会出现 `timelapse`、`X2D end gcode` 等字样，全文搜索会误匹配。

### 1.2 层分隔标志

BambuLab 机器（X2D 等）层分隔标志（出现在可执行块内，每层末尾）：

```
;======== X2D timelapse gcode ========
; SKIPPABLE_START
; SKIPTYPE: timelapse
```

- **主标志**：`timelapse gcode`（层末标志，BambuLab 带延时摄影机型）
- **回退标志**：`SKIPTYPE: timelapse`
- **二级回退**：`; LAYER_HEIGHT:`（层首标志，关闭延时或非 BambuLab 机型使用）
  - ⚠️ 支撑层也会插入此标记（见 pitfalls 坑10），按出现顺序计数包含支撑层
  - 只在主标志未匹配到任何层时才启用回退，避免双重计数
- ⚠️ **`; CHANGE_LAYER` 不可靠**（后跟 `; Z_HEIGHT:` 易重复计数）

> **策略**：脚本应先尝试 timelapse 标志，若解析到 0 层则回退到 `; LAYER_HEIGHT:`。两种标志不能混用，否则会重复计数。

### 1.3 挤出模式

BambuStudio 使用 **M83（相对挤出模式）**：

| E 值 | 含义 |
|------|------|
| `E0` | 不挤出（该段无进料） |
| `E.4` | 进料 0.4mm（unretract） |
| `E-.38` | 回缩 0.38mm（retract + wipe） |

每行 E 值是**相对增量**，不是绝对位置。**置零用 `E0`，绝不删除 E 参数**（删除会触发 GCodeProcessor 解析异常，见坑2）。

### 1.4 FEATURE 标记

`; FEATURE: <类型>` 标记后续行的挤出类型：

| FEATURE | 说明 | 是否填充 |
|---------|------|----------|
| `Outer wall` | 外墙 | 否 |
| `Inner wall` | 内墙 | 否 |
| `Bottom surface` | 底面填充 | **是** |
| `Top surface` | 顶面填充 | **是** |
| `Internal solid infill` | 内部实心填充 | **是** |
| `Sparse infill` | 稀疏填充 | **是** |
| `Gap infill` | 缝隙填充 | **是** |
| `Custom` | 自定义 G-code | 否 |

### 1.5 挤出组结构

典型结构（进料→走线→回缩→抬升循环）：

```
G1 Z.6 F60000              ← Z 抬升（travel 高度）
G1 X232.499 Y181.673 Z.6   ← travel 到新位置
G1 Z.2                     ← Z 下降到打印高度
G1 E.4 F1800               ← 进料（unretract）
G1 F6300                   ← 设速
M204 S500                  ← 设加速度
G3 X232.422 Y182.147 I-4.912 J-.553 E.01875   ← 走线（extrusion move）
; WIPE_START
G1 X232.499 Y181.673 E-.38   ← WIPE 擦拭回缩
; WIPE_END
G1 E-.02 F1800              ← 小回缩
M204 S6000
G1 Z.6 F60000              ← Z 抬升，进入下一段
```

### 1.6 数字格式

BambuStudio G-code 中数字**无前导零**：`Z.2`（非 `Z0.2`）、`E.4`（非 `E0.4`）、`E-.38`。

正则匹配数字：`[-+]?(?:\d+\.?\d*|\.\d+)`

---

## 2. 后处理脚本机制

### 2.1 调用方式

- 配置位置：**其他 → 打印后处理脚本**
- **同步阻塞调用**：BambuStudio 用 `CreateProcessW` 创建进程并**等待其退出**才继续
- 脚本完成后，BambuStudio 会用 **GCodeProcessor 重新解析修改后的 G-code** 更新预览和统计
- 源码位置：`src/libslic3r/PostProcessor.cpp`（基于 PrusaSlicer）

### 2.2 可执行后缀（关键）

BambuStudio 的 `run_script` **只识别两种后缀**：

| 后缀 | 执行方式 |
|------|---------|
| `.bat` | `cmd.exe /C` 执行 |
| `.pl` | 内置 perl.exe 执行 |
| **其他（含 `.py`）** | ❌ 不被任何解释器包裹，`CreateProcessW` 直接执行非 PE 文件失败 |

> **铁律**：`.py` 不能直接填入后处理字段，必须通过 `.bat` 中转调用。

### 2.3 参数传递机制

BambuStudio `run_script`（Windows）：

1. `CommandLineToArgvW` 将用户填写的脚本字符串拆分为参数数组
2. 若是 `.bat`，前缀 `cmd.exe /C`
3. 依次追加用户参数
4. **最后自动追加 gcode 文件路径**（自动加引号处理空格）

最终命令：`cmd.exe /C <用户脚本及参数> <gcode路径>`

对应到 Python 脚本：
- gcode 路径始终在 `sys.argv[-1]`
- 用户参数在 `sys.argv[1:-1]`
- POSIX 平台用 `<shell> -c "<用户脚本> '<gcode路径>'"`，gcode 路径单引号包裹

### 2.4 路径转义陷阱

BambuStudio 配置系统会解析路径中的转义字符，反斜杠 `\` 后跟特定字母被当转义序列：

| 转义序列 | 实际效果 | 路径后果 |
|---------|---------|---------|
| `\f` | 换页符 | `\flow_comp` 被破坏 |
| `\b` | 退格符 | `\bambu_tool` 被破坏 |
| `\t` | 制表符 | `\temp` 被破坏 |
| `\n` | 换行符 | `\new_folder` 被破坏 |

> **铁律**：后处理字段中所有路径**用正斜杠 `/`**。Windows、BambuStudio、cmd.exe 的 `cd /d "%~dp0"` 都接受正斜杠。

```
❌ D:\bambu_tool\flow_comp.bat 0.2 1.0
✅ D:/bambu_tool/flow_comp.bat 0.2 1.0
```

---

## 3. 命名规则（需求5：.3mf → .py 参数传递）

### 3.1 文件命名约定

一个后处理项目 = 一个文件夹，文件夹内三件套**同名**：

```
<project_name>/
├── <project_name>.py     ← 主脚本
├── <project_name>.bat    ← 调用器（同名同目录）
├── <project_name>.md     ← 使用说明
└── <project_name>.log    ← 运行日志（自动生成）
```

- `<project_name>` 用小写+下划线，如 `remove_bottom_spiral_islands`、`flow_comp`
- `.bat` 用 `%~dp0` 定位同目录 `.py`，**绝不硬编码绝对路径**
- `.log` 与脚本同名，自动生成在同目录

### 3.2 参数传递链（.3mf → .py）

```
.3mf 项目（BambuStudio）
   │  切片
   ▼
gcode 文件
   │  BambuStudio 后处理字段填写：
   │  D:/py/<project_name>.bat <参数1> <参数2> ...
   ▼
.bat（%* 透传 + 自动追加的 gcode 路径）
   │  py "%~dp0<project_name>.py" %*
   ▼
.py 接收：
   sys.argv[1:-1] = 用户参数
   sys.argv[-1]   = gcode 路径
```

> **核心设计**：参数通过 BambuStudio 后处理字段传递，**不写死在脚本里**。换不同 .3mf 时只改字段里的数字，不动脚本。

### 3.3 gcode 路径自动识别

脚本内不假设 gcode 在固定位置，用 `os.path.isfile` 自动识别 argv 中哪个是文件路径：

```python
gcode_path = None
user_args = []
for a in sys.argv[1:]:
    if gcode_path is None and os.path.isfile(a):
        gcode_path = a
    else:
        user_args.append(a)
```

这样参数顺序灵活，容错性好。

### 3.4 层号参数约定

层号参数支持正负（与 Python 负索引一致）：
- 正数：从底层数（1 = 第 1 层）
- 负数：从顶层数（-1 = 最顶层），换算 `总层数 - k + 1`
- 支持逗号分隔混合写法：`1,-1`、`1,2,3,4`、`-1,-2,-3,-4`
- 0 无效，超范围自动跳过

### 3.5 后处理字段填写示例

```
D:/py/remove_bottom_spiral_islands.bat 5.0 1              # 阈值5.0，第1层
D:/py/remove_bottom_spiral_islands.bat 3.0 1,2,3,4        # 阈值3.0，底部4层
D:/py/remove_bottom_spiral_islands.bat 3.0 -1,-2,-3,-4    # 阈值3.0，顶部4层
D:/py/remove_bottom_spiral_islands.bat                    # 默认值
```

---

## 4. .bat 编写规则

### 4.1 标准模板

```bat
@echo off
cd /d "%~dp0"
py "%~dp0<project_name>.py" %*
echo.
echo ERRORLEVEL=%ERRORLEVEL%
```

- `%~dp0` = .bat 所在目录（自动定位同目录 .py）
- `%*` = 透传所有参数（含 BambuStudio 附加的 gcode 路径）
- `cd /d "%~dp0"` 确保工作目录正确（正斜杠路径也能正常工作）

### 4.2 铁律

| 规则 | 原因 |
|------|------|
| ❌ 绝不能有 `pause` | 同步阻塞，`pause` 让 cmd 永不退出，BambuStudio 卡死闪退（坑1） |
| ✅ 文件用 CRLF 行尾 | Windows 兼容 |
| ✅ Python 不在 PATH 时写完整路径 | `"C:\Python311\python.exe" "%~dp0xxx.py" %*`（坑6） |
| ✅ 用 `py` 或 `python` 命令 | 视环境而定，`py` 是 Python launcher 更通用 |

### 4.3 Dry-run 变体（调试用）

```bat
@echo off
cd /d "%~dp0"
set <PROJECT>_DRY_RUN=1
py "%~dp0<project_name>.py" %*
echo.
echo ERRORLEVEL=%ERRORLEVEL%
```

---

## 5. 日志规则（需求4）

### 5.1 基本要求

- 日志文件与脚本**同名**，扩展名 `.log`，生成在脚本同目录
- **覆盖式**：每次运行覆盖之前的 log（数据量大不累积）
- 同时输出到控制台和文件（Tee 模式），便于有/无控制台两种场景

### 5.2 实现方式

```python
import sys, os
LOG_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                        os.path.basename(__file__).rsplit('.', 1)[0] + '.log')

class Tee:
    def __init__(self, *streams): self.streams = streams
    def write(self, data):
        for s in self.streams:
            try: s.write(data); s.flush()
            except Exception: pass
    def flush(self):
        for s in self.streams:
            try: s.flush()
            except Exception: pass

# 覆盖模式：'w' 而非 'a'
log_file = open(LOG_PATH, 'w', encoding='utf-8')
sys.stdout = Tee(sys.stdout, log_file)
sys.stderr = Tee(sys.stderr, log_file)
```

> **关键**：`open(LOG_PATH, 'w')` 是覆盖模式。若需保留历史，改 `'a'`，但需求4明确"数据量大可覆盖"，故默认 `'w'`。

### 5.3 日志内容建议

```
[2026-06-24 10:30:00] ===== remove_bottom_spiral_islands 启动 =====
[输入] gcode: C:\...\test.gcode
[输入] 阈值: 3.0mm  层号: 1,2,3,4
[解析] 总层数: 9
[处理] 第1层: 挤出组 12, 清除短线 5 条
[处理] 第2层: ...
[结果] 共修改 23 行 G-code
[耗时] 0.45s
[状态] 成功 (ERRORLEVEL=0)
```

---

## 6. G-code 修改安全规则

### 6.1 只改走线行（extrusion move）

**只修改走线行的 E 值**，绝不修改：

| 行类型 | 示例 | 为什么不能改 |
|--------|------|-------------|
| 进料行（unretract） | `G1 E.4 F1800`（有 E 无 XY） | 驱动挤出机状态机 |
| 回缩行（retract） | `G1 X... E-.38`（E < 0） | 驱动挤出机状态机 |
| WIPE 段内行 | `; WIPE_START` 到 `; WIPE_END` 之间 | GCodeProcessor 的 ReservedTags，特殊处理 |
| 小回缩行 | `G1 E-.02 F1800` | 驱动状态机 |

> `WIPE_START` / `WIPE_END` 是 GCodeProcessor 的 **ReservedTags**，修改其内 E 值会破坏 WIPE 段处理和挤出机状态机，导致解析异常闪退（坑3）。

### 6.2 走线行判定

走线行包括 **G0/G1（直线）和 G2/G3（圆弧）**——BambuStudio 大量使用 G3 圆弧走线，必须纳入。同时要排除 **G10/G11（回缩/回填命令）**，它们虽以 `G1` 开头但绝不能误判。

```python
# 用正则提取命令编号，避免 startswith("G1") 误匹配 G10/G11
m = re.match(r'G(\d+)', s)
if not m or m.group(1) not in ("0", "1", "2", "3"):
    return False   # 排除 G10/G11 及非走线命令
if not ("X" in s or "Y" in s):       # 必须有 XY
    return False   # 排除纯 E 行（进料/回缩）
em = re.search(r'E([-+]?(?:\d+\.?\d*|\.\d+))', s)
if em and float(em.group(1)) > 0:    # 只改正 E
    # 安全修改
```

> ⚠️ **常见错误**：用 `s.startswith("G1")` 判定走线行——这会误匹配 `G10`（回缩）/ `G11`（回填），也会漏掉 `G2`/`G3` 圆弧走线。

### 6.3 置零而非删除

把 `G1 E.4 F1800` 改成 `G1 E0 F1800`（保持参数结构完整），**不要**改成 `G1 F1800`（删 E）。M83 相对模式下 E0 = 不挤出，效果等同，且 GCodeProcessor 能正常解析（坑2）。

### 6.4 幂等性

脚本对已处理文件再运行应 **0 修改**。例如 E0 的走线簇长度仍 < 阈值，但 E 已是 0，再置 0 无变化。

---

## 7. GCodeProcessor 源码关键位置

源码：[src/libslic3r/GCode/GCodeProcessor.cpp](https://github.com/bambulab/BambuStudio/blob/master/src/libslic3r/GCode/GCodeProcessor.cpp)

### 7.1 ReservedTags（保留标签）

```cpp
const std::vector<std::string> GCodeProcessor::ReservedTags = {
    " FEATURE: ",
    " WIPE_START",      // 后处理脚本绝不能破坏 WIPE 段的 E 值
    " WIPE_END",
    " WIPE_TOWER_START",
    " WIPE_TOWER_END",
    " CP_TOOLCHANGE_WIPE",
    // ...
};
```

### 7.2 命令注册

```cpp
{"G1",  [this](...) { process_G1(line); }},    // Move
{"G2",  [this](...) { process_G2_G3(line); }}, // CW Arc
{"G3",  [this](...) { process_G2_G3(line); }}, // CCW Arc
{"G10", [this](...) { process_G10(line); }},    // Retract
{"G11", [this](...) { process_G11(line); }},    // Unretract
```

### 7.3 潜在崩溃风险点

| 位置 | 风险 | 条件 |
|------|------|------|
| `layers_time[block.layer_id - 1]` | SIZE_SIZE 越界 | layer_id 为 0（无符号下溢） |
| `filament_diameters[filament_id]` 用于除法 | 除零 | diameter 为 0 |
| `get_nozzle_from_id()->extruder_id` | 空指针 | 返回 nullptr 时未检查 |

### 7.4 WIPE 处理

```cpp
const float GCodeProcessor::Wipe_Width = 0.05f;
const float GCodeProcessor::Wipe_Height = 0.05f;
```

---

## 8. 调试技巧

### 8.1 Dry-run 模式

环境变量 `<PROJECT>_DRY_RUN=1` 时只分析不修改文件，排查闪退是否由 G-code 修改引起：

```bat
@echo off
cd /d "%~dp0"
set RBSI_DRY_RUN=1
py "%~dp0remove_bottom_spiral_islands.py" %*
```

### 8.2 闪退排查顺序

1. 用 dry-run .bat 替换正常 .bat → 若仍闪退，问题在 BambuStudio 后处理机制本身（如路径、.py 直跑）
2. 若 dry-run 不闪退 → 问题在 G-code 修改 → 逐步减少修改范围定位
3. 检查是否误改了 WIPE/进料/回缩行（坑3）
4. 检查是否删除了 E 参数（坑2）
5. 检查是否误匹配了 CONFIG 块（坑4）

### 8.3 参考项目

- [GeekDetour/BrickLayers](https://github.com/GeekDetour/BrickLayers) — PrusaSlicer/OrcaSlicer/BambuStudio 通用后处理脚本
- [G-code Export and Processing (DeepWiki)](https://deepwiki.com/bambulab/BambuStudio/6.4-g-code-export-and-processing)
- [Reload Preview after Post-processor (Issue #5279)](https://github.com/bambulab/BambuStudio/issues/5279)
