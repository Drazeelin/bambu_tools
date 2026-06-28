# BambuStudio 后处理脚本踩坑合集

> 整合自两个实战项目的全部踩坑经验。每条含：现象 / 根因 / 解决。
> 严重程度：⚠️⚠️⚠️ 致命闪退 ｜ ⚠️⚠️ 功能异常 ｜ ⚠️ 行为偏差

---

## ⚠️⚠️⚠️ 坑1：`pause` 导致 BambuStudio 闪退

**现象**：脚本执行成功（ERRORLEVEL=0），但 BambuStudio 闪退。

**根因**：BambuStudio 后处理是**同步阻塞**的——等待脚本进程退出才继续。`pause` 让 cmd 永远不退出，BambuStudio 主线程被卡死，最终闪退。

**解决**：.bat 中**去掉 `pause`**。处理结果改为写入日志文件（脚本同目录 `.log`）。

---

## ⚠️⚠️⚠️ 坑2：删除 E 参数导致 GCodeProcessor 解析异常

**现象**：去掉 pause 后仍闪退。

**根因**：把 `G1 E.4 F1800` 删成 `G1 F1800`（无 E），`G3 ...E.00664` 删成 `G3 ...`（无 E 的圆弧）。BambuStudio 后处理完成后用 GCodeProcessor 重新解析 G-code 更新预览/统计，参数缺失触发解析器异常。

**解决**：改为 **E=0** 而非删除 E，保持每行参数结构完整：`G1 E.4 F1800` → `G1 E0 F1800`。M83 相对模式下 E0 = 不挤出，效果等同。

---

## ⚠️⚠️⚠️ 坑3：修改进料/回缩/WIPE 行的 E 值导致闪退

**现象**：E=0 方案后仍闪退。

**根因**：分析 GCodeProcessor 源码（`src/libslic3r/GCode/GCodeProcessor.cpp`）发现：
- `WIPE_START` / `WIPE_END` 是 GCodeProcessor 的 **ReservedTags**���会被特殊处理（擦拭体积计算等）
- 进料（unretract）/回缩（retract）驱动挤出机状态机
- 修改这些行的 E 值破坏了 WIPE 段处理和挤出机状态机

**解决**：**只修改走线行（extrusion move）的 E 值**，绝不修改：
- 进料行（`G1 E.4 F1800`，有 E 无 XY）
- 回缩行（`G1 X... E-.38`，E < 0）
- WIPE 段内行（`; WIPE_START` 到 `; WIPE_END` 之间）
- 小回缩行（`G1 E-.02 F1800`）

走线行 E0 在 M83 相对模式下表示该段不挤出，但进料/回缩循环仍正常执行，喷嘴压力由回缩释放，不会漏料。

---

## ⚠️⚠️ 坑4：CONFIG 块误匹配 timelapse

**现象**：层计数错误（19 层而非 9 层）。

**根因**：CONFIG 块的 `change_filament_gcode` 字段值中含 `timelapse` 字样，全文搜索时误匹配。

**解决**：只在 `EXECUTABLE_BLOCK_START` 之后搜索层分隔标志。

---

## ⚠️⚠️ 坑5：BambuStudio 后处理脚本 Win32 error 5（路径转义）

**现象**：
```
Failed starting the script D:\bambu_tool_flow_compC:WUsers\...
Win32 error: 5
```
路径被拼乱，`D:\bambu_tool\flow_comp.bat` 变成 `D:\bambu_tool_flow_compC:WUsers...`。

**根因**：BambuStudio 配置系统解析路径中的转义字符，反斜杠 `\` 后跟特定字母被当转义序列：

| 转义序列 | 实际效果 | 路径后果 |
|---------|---------|---------|
| `\f` | 换页符 | `\flow_comp` 被破坏 |
| `\b` | 退格符 | `\bambu_tool` 被破坏 |
| `\t` | 制表符 | `\temp` 被破坏 |
| `\n` | 换行符 | `\new_folder` 被破坏 |

**解决**：后处理脚本字段中**所有路径用正斜杠 `/`**：
```
❌ D:\bambu_tool\flow_comp.bat 0.2 1.0
✅ D:/bambu_tool/flow_comp.bat 0.2 1.0
```
Windows、BambuStudio、cmd.exe 的 `cd /d "%~dp0"` 都接受正斜杠。

---

## ⚠️⚠️ 坑6：.py 文件不能直接作为后处理脚本

**现象**：后处理脚本字段填了 `.py` 路径，报 Win32 error 5 或脚本不执行。

**根因**：BambuStudio 的 `run_script` 只识别两种后缀：
- `.bat` → `cmd.exe /C` 执行
- `.pl` → 内置 perl.exe 执行

其他后缀（含 `.py`）不会被任何解释器包裹，`CreateProcessW` 直接执行非 PE 文件失败。

**解决**：必须通过 `.bat` 中转：
```bat
@echo off
cd /d "%~dp0"
python "%~dp0flow_comp.py" %*
```

---

## ⚠️⚠️ 坑7：回抽行被误修改

**现象**：补偿后 gcode 的回抽/回填行 E 值被改变，回抽距离变化，打印拉丝。

**根因**：回抽行格式 `G1 E-.4 F1800`（纯 E 无 XY），若只判断"含 E 就修改"，会误改回抽距离。

**解决**：修改 E 值时增加条件——**必须有 X 或 Y 坐标且 E 为正值**才算打印挤出行：
```python
if s.startswith('G1') or s.startswith('G0'):
    em = re.search(r'E(-?[\d.]+)', s)
    if em and ('X' in s or 'Y' in s):   # 关键：必须有XY
        e_val = float(em.group(1))
        if e_val > 0:                     # 关键：只改正E
            # 修改E值
```

---

## ⚠️ 坑8：BambuStudio 数字格式

**现象**：正则匹配数字失败。

**根因**：BambuStudio G-code 中数字**无前导零**：`Z.2`（非 `Z0.2`）、`E.4`（非 `E0.4`）、`E-.38`。

**解决**：正则用 `[-+]?(?:\d+\.?\d*|\.\d+)` 匹配。

---

## ⚠️ 坑9：G-code 层分界标记选择

**现象**：解析 gcode 时层计数错误，0 层或层数翻倍。

**根因1**：`; CHANGE_LAYER` 不可靠——后跟 `; Z_HEIGHT:`，用两个标记分别触发"层开始"会重复计数。

**根因2**：配置区字符串误触发。解析打印结束标记用 `if "X2D end gcode" in line`，但配置区的 `machine_end_gcode` 模板字符串里也包含 "X2D end gcode"，导致在配置区就误触发结束标记，跳过所有层。

**解决**：
- 层分界：**只用 `; LAYER_HEIGHT:` 作为唯一标记**（或 `timelapse gcode` 主标志）
- 结束标记：用 `startswith(";======== X2D end gcode")` 精确匹配，**不用 `in`**

```python
# 正确
if s.startswith(";======== X2D end gcode"):
    in_end = True
# 错误（配置区模板字符串会误触发）
if "X2D end gcode" in s:
    in_end = True
```

---

## ⚠️ 坑10：支撑层与对象层层高混淆

**现象**：解析到 22 层但模型实际只有 20 层，层段统计混乱。

**根因**：BambuStudio 对支撑层和对象层分别插入 `; LAYER_HEIGHT:` 标记。支撑层层高可能为 0.4mm（对象层的 2 倍），两者交替出现。

**解决**：
- 支撑层会被 `calc_multiplier` 钳位到 MAX_FLOW_RATIO（通常 1.0），不修改
- 层数范围参数（layer_start/end）按出现顺序计数，**包含支撑层**
- 只想处理对象层时，用层高阈值过滤（如 `lh < 0.3`）

---

## ⚠️ 坑11：Python 不在 PATH

**现象**：.bat 执行后没有输出，gcode 未被修改。

**根因**：Windows 上 Python 可能未加入系统 PATH，`python` / `py` 命令找不到。

**解决**：.bat 中写 Python 完整路径：
```bat
"C:\Python311\python.exe" "%~dp0flow_comp.py" %*
```
或确认 Python 已安装并加入 PATH：`python --version`。

---

## 速查表：闪退排查决策树

```
BambuStudio 闪退
├── .bat 里有 pause? → 去掉（坑1）
├── 后处理字段填了 .py? → 改填 .bat（坑6）
├── 路径用了反斜杠? → 改正斜杠（坑5）
├── Python 不在 PATH? → 写完整路径（坑11）
└── 以上都不是 → G-code 修改问题
    ├── 用 dry-run .bat 测试
    │   ├── 仍闪退 → 后处理机制问题，检查参数数量/路径
    │   └── 不闪退 → G-code 修改问题
    │       ├── 删了 E 参数? → 改 E0（坑2）
    │       ├── 改了 WIPE/进料/回缩行? → 只改走线行（坑3）
    │       ├── 误改了回抽行? → 加 XY+正E 判定（坑7）
    │       └── CONFIG 块误匹配? → 只搜 EXECUTABLE_BLOCK（坑4）
```
