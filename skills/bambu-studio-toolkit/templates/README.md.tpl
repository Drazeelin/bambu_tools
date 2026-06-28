# <PROJECT_NAME>

> BambuStudio 后处理脚本 —— <一行描述功能>

## 功能

<详细说明这个脚本做什么、解决什么问题。>

## 文件说明

| 文件 | 说明 |
|------|------|
| `<PROJECT_NAME>.py` | 主处理脚本 |
| `<PROJECT_NAME>.bat` | 调用器（BambuStudio 后处理字段填这个） |
| `<PROJECT_NAME>.md` | 本使用说明 |
| `<PROJECT_NAME>.log` | 运行日志（自动生成，覆盖式） |

## 安装

1. 将整个 `<PROJECT_NAME>/` 文件夹放到 Windows 任意位置，如 `D:/py/<PROJECT_NAME>/`
2. 确认 Python 已安装并在 PATH（`python --version` 可用），否则编辑 `.bat` 写完整 Python 路径

## 配置

在 BambuStudio 中：**其他 → 打印后处理脚本**，填写：

```
D:/py/<PROJECT_NAME>/<PROJECT_NAME>.bat <参数1> <参数2>
```

> ⚠️ **路径必须用正斜杠 `/`**，反斜杠会触发 BambuStudio 转义解析导致路径损坏。

### 参数说明

| 参数 | 说明 | 默认值 | 示例 |
|------|------|--------|------|
| 参数1 | <说明> | <默认> | <示例> |
| 参数2 | <说明> | <默认> | <示例> |

gcode 文件路径由 BambuStudio 自动追加在末尾，无需填写。

### 常用配置示例

```
D:/py/<PROJECT_NAME>/<PROJECT_NAME>.bat 5.0 1
D:/py/<PROJECT_NAME>/<PROJECT_NAME>.bat 3.0 1,2,3,4
D:/py/<PROJECT_NAME>/<PROJECT_NAME>.bat 3.0 -1,-2,-3,-4
D:/py/<PROJECT_NAME>/<PROJECT_NAME>.bat
```

换不同 .3mf 项目时只改参数数字，不动脚本。

## 日志

每次运行在脚本同目录生成 `<PROJECT_NAME>.log`（**覆盖式**，不累积）。包含输入参数、解析结果、修改统计、耗时、状态。

## 调试

### Dry-run 模式

设置环境变量 `<PROJECT>_DRY_RUN=1` 只分析不修改文件，用于排查闪退：

```bat
@echo off
cd /d "%~dp0"
set <PROJECT>_DRY_RUN=1
py "%~dp0<PROJECT_NAME>.py" %*
```

### 闪退排查

若 BambuStudio 执行后处理时闪退，按顺序检查：

1. `.bat` 里**不能有 `pause`**（会卡死 BambuStudio）
2. 后处理字段填的是 `.bat` 路径而非 `.py`（`.py` 无法直接执行）
3. 路径用正斜杠 `/`（反斜杠触发转义损坏）
4. Python 在 PATH 中
5. 用 dry-run 排查是否 G-code 修改问题
6. 查看日志 `<PROJECT_NAME>.log`

## 注意事项

- 脚本只修改 G-code 的 `EXECUTABLE_BLOCK` 区域
- 遵循 BambuStudio 后处理安全规则：只改走线行 E 值，不改进料/回缩/WIPE 行
- 置零用 `E0`，不删除 E 参数
- 脚本具有幂等性，重复运行不产生额外修改
