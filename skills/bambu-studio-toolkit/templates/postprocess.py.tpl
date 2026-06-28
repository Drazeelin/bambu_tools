#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
<PROJECT_NAME> — BambuStudio 后处理脚本

描述：<一行说明这个脚本做什么>

用法（在 BambuStudio 后处理字段填写）：
    D:/path/to/<PROJECT_NAME>.bat <参数1> <参数2> ...

    BambuStudio 会自动在末尾追加 gcode 文件路径。

参数：
    <参数1>  : <说明，默认 X>
    <参数2>  : <说明，默认 Y>

日志：
    脚本同目录生成 <PROJECT_NAME>.log（覆盖式）。

Dry-run：
    设置环境变量 <PROJECT>_DRY_RUN=1 只分析不修改。
"""

import sys
import os
import re
import time
from datetime import datetime

# ============================================================
# 配置区
# ============================================================
PROJECT_NAME = "<PROJECT_NAME>"          # 项目名（与文件名一致）
DRY_RUN_ENV = "<PROJECT>_DRY_RUN"        # dry-run 环境变量名

# 默认参数（BambuStudio 字段未填参数时使用）
DEFAULT_PARAM1 = 5.0
DEFAULT_PARAM2 = "1"

# ============================================================
# 日志（Tee：同时输出到控制台和文件，覆盖式）
# ============================================================
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
LOG_PATH = os.path.join(SCRIPT_DIR, PROJECT_NAME + ".log")


class Tee:
    """同时写入多个流。"""
    def __init__(self, *streams):
        self.streams = streams

    def write(self, data):
        for s in self.streams:
            try:
                s.write(data)
                s.flush()
            except Exception:
                pass

    def flush(self):
        for s in self.streams:
            try:
                s.flush()
            except Exception:
                pass


def log(msg=""):
    """带时间戳的日志输出。"""
    ts = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    print(f"[{ts}] {msg}")


# ============================================================
# G-code 解析工具
# ============================================================
# BambuStudio 数字格式：无前导零（Z.2 / E.4 / E-.38）
NUM_RE = re.compile(r'[-+]?(?:\d+\.?\d*|\.\d+)')


def find_executable_block(lines):
    """定位 EXECUTABLE_BLOCK_START 的行号，返回其后起始索引。
    CONFIG 块含模板字符串（timelapse / end gcode 等），绝不能在它之前搜索。"""
    for i, line in enumerate(lines):
        if "; EXECUTABLE_BLOCK_START" in line:
            return i + 1
    return 0


def split_layers(lines, start_idx):
    """按层分隔标志切分可执行块。返回 [(layer_no, start, end), ...]，end 为 exclusive。
    主标志：timelapse gcode / SKIPTYPE: timelapse（层末标志，BambuLab 带延时摄影机型）
    回退标志：; LAYER_HEIGHT:（层首标志，关闭延时或非 BambuLab 机型；含支撑层标记，见坑10）"""
    # 定位 EXECUTABLE_BLOCK_END
    end_idx = len(lines)
    for i in range(start_idx, len(lines)):
        if "; EXECUTABLE_BLOCK_END" in lines[i]:
            end_idx = i
            break

    # 收集层边界位置
    bounds = []
    for i in range(start_idx, end_idx):
        s = lines[i]
        if "timelapse gcode" in s or "SKIPTYPE: timelapse" in s:
            bounds.append(i + 1)   # 层末标志：边界在标志行之后
    if not bounds:
        # 回退：LAYER_HEIGHT 层首标志（边界在标志行处）
        for i in range(start_idx, end_idx):
            if lines[i].startswith("; LAYER_HEIGHT:"):
                bounds.append(i)

    # 构建层区间
    cuts = sorted(set([start_idx] + bounds + [end_idx]))
    layers = []
    for k in range(len(cuts) - 1):
        ls, le = cuts[k], cuts[k + 1]
        if ls < le:  # 跳过空区间
            layers.append((len(layers), ls, le))
    return layers


def parse_layer_spec(spec, total_layers):
    """解析层号参数。正数从底（1=第1层），负数从顶（-1=最顶层）。
    支持逗号分隔混合：1,-1,2。返回 0-based 层号集合。"""
    result = set()
    for part in spec.split(","):
        part = part.strip()
        if not part:
            continue
        try:
            n = int(part)
        except ValueError:
            log(f"[警告] 忽略无效层号参数: '{part}'（支持整数或逗号分隔，如 1,2,-1）")
            continue
        if n == 0:
            continue
        if n < 0:
            n = total_layers + n + 1  # -1 -> total
        if 1 <= n <= total_layers:
            result.add(n - 1)  # 转 0-based
    return result


def is_extrusion_move(line):
    """判断是否为走线行（extrusion move）：G0/G1/G2/G3 + 有 XY + E 为正。
    排除 G10/G11（回缩/回填命令）、纯 E 行、WIPE 段（见 pitfalls 坑3、坑7）。
    注意：G2/G3 圆弧同样是走线行，必须纳入；G10/G11 虽以 G1 开头但绝不能误判。"""
    m = re.match(r'G(\d+)', line)
    if not m or m.group(1) not in ("0", "1", "2", "3"):
        return False
    if not ("X" in line or "Y" in line):
        return False
    em = re.search(r'E([-+]?(?:\d+\.?\d*|\.\d+))', line)
    if not em:
        return False
    try:
        return float(em.group(1)) > 0
    except ValueError:
        return False


# ============================================================
# 核心处理逻辑（按项目改写）
# ============================================================
def process_gcode(lines, user_args, dry_run):
    """处理 G-code。返回 (新行列表, 修改统计)。"""
    start_idx = find_executable_block(lines)
    layers = split_layers(lines, start_idx)
    total = len(layers)
    log(f"[解析] EXECUTABLE_BLOCK 起始行: {start_idx}, 总层数: {total}")

    if total == 0:
        log("[警告] 未解析到任何层，退出")
        return lines, 0

    # 解析参数
    param1 = float(user_args[0]) if len(user_args) > 0 else DEFAULT_PARAM1
    layer_spec = user_args[1] if len(user_args) > 1 else DEFAULT_PARAM2
    target_layers = parse_layer_spec(layer_spec, total)
    log(f"[输入] 参数1={param1}, 目标层={sorted(target_layers)} (0-based)")

    modified_count = 0
    new_lines = list(lines)

    for layer_no, ls, le in layers:
        if layer_no not in target_layers:
            continue
        # === 在此实现具体处理 ===
        # 示例：遍历该层走线行
        for i in range(ls, le):
            if is_extrusion_move(new_lines[i]):
                # TODO: 实现具体修改逻辑
                # 安全规则：只改走线行 E 值，置零用 E0 不删除
                pass
        # ========================

    log(f"[结果] 共修改 {modified_count} 行 G-code")
    return new_lines, modified_count


# ============================================================
# 主入口
# ============================================================
def main():
    t0 = time.time()
    dry_run = os.environ.get(DRY_RUN_ENV, "").lower() in ("1", "true", "yes")

    # 初始化日志（覆盖模式；脚本目录不可写时回退到系统 temp）
    try:
        log_file = open(LOG_PATH, "w", encoding="utf-8")
    except OSError:
        import tempfile
        LOG_PATH = os.path.join(tempfile.gettempdir(), PROJECT_NAME + ".log")
        log_file = open(LOG_PATH, "w", encoding="utf-8")
    sys.stdout = Tee(sys.__stdout__, log_file)
    sys.stderr = Tee(sys.__stderr__, log_file)

    log(f"===== {PROJECT_NAME} 启动 =====")
    log(f"[模式] {'DRY-RUN（不修改文件）' if dry_run else '正常'}")

    # 分离 gcode 路径和用户参数（gcode 路径自动识别）
    gcode_path = None
    user_args = []
    for a in sys.argv[1:]:
        if gcode_path is None and os.path.isfile(a):
            gcode_path = a
        else:
            user_args.append(a)

    if not gcode_path:
        log("[错误] 未找到 gcode 文件路径")
        log(f"[调试] sys.argv = {sys.argv}")
        sys.exit(1)

    log(f"[输入] gcode: {gcode_path}")
    log(f"[输入] 用户参数: {user_args}")

    # 读取 gcode（newline="" 保留原始换行符，避免 CRLF↔LF 转换；
    #           写回也用 newline="" 保持一致）
    try:
        with open(gcode_path, "r", encoding="utf-8", errors="replace", newline="") as f:
            lines = f.readlines()
    except Exception as e:
        log(f"[错误] 读取 gcode 失败: {e}")
        sys.exit(1)

    # 处理
    new_lines, modified = process_gcode(lines, user_args, dry_run)

    # 写回（dry-run 不写）
    if dry_run:
        log("[Dry-run] 跳过写回")
    elif modified > 0:
        try:
            with open(gcode_path, "w", encoding="utf-8", newline="") as f:
                f.writelines(new_lines)
            log(f"[写回] 成功，修改 {modified} 行")
        except Exception as e:
            log(f"[错误] 写回失败: {e}")
            sys.exit(1)
    else:
        log("[写回] 无修改，跳过")

    elapsed = time.time() - t0
    log(f"[耗时] {elapsed:.2f}s")
    log(f"[状态] 成功 (ERRORLEVEL=0)")
    log_file.close()
    sys.exit(0)


if __name__ == "__main__":
    main()
