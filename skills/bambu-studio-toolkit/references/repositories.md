# 拓竹切片软件资料库索引

> 本文件汇总拓竹切片软件（Bambu Studio）相关的全部官方与生态资料库，按用途分类。
> Skill 主流程会优先查阅本索引来定位资料。

## 一、官方核心仓库（GitHub: bambulab）

| 仓库 | 地址 | 语言 | 说明 |
|------|------|------|------|
| **BambuStudio** | https://github.com/bambulab/BambuStudio | C++ | ⭐ 切片软件本体，基于 PrusaSlicer，AGPLv3。**绝大多数开发任务的起点** |
| Bambu-Handy | https://github.com/bambulab/Bambu-Handy | — | 移动端 App（已停更，最后更新 2023-08） |
| wxWidgets | https://github.com/bambulab/wxWidgets | C++ | UI 框架 fork |
| boost | https://github.com/bambulab/boost | C++ | Boost 库快照 |
| gmp | https://github.com/bambulab/gmp | C | 高精度算术库 |
| libnoise | https://github.com/bambulab/libnoise | C++ | 噪声生成库（FuzzySkin 等用到） |
| ffmpeg_prebuilts | https://github.com/bambulab/ffmpeg_prebuilts | — | Bambu Studio 使用的 ffmpeg 预编译库 |

> **快速克隆**（配合 github-connector skill）：
> ```bash
> source <skill-directory>/../github-connector/scripts/get_token.sh github \
>   && git clone --depth 1 https://oauth2:${GITHUB_TOKEN}@github.com/bambulab/BambuStudio.git
> ```
> 若未安装 github-connector，直接：`git clone --depth 1 https://github.com/bambulab/BambuStudio.git`

## 二、BambuStudio 仓库关键入口

| 资源 | 链接 | 用途 |
|------|------|------|
| README | https://github.com/bambulab/BambuStudio | 功能概览、技术血统 |
| **Wiki** | https://github.com/bambulab/BambuStudio/wiki | 编译指南、架构说明 |
| Windows 编译 | https://github.com/bambulab/BambuStudio/wiki/Windows-Compile-Guide | Win 构建 |
| Mac 编译 | https://github.com/bambulab/BambuStudio/wiki/Mac-Compile-Guide | macOS 构建 |
| Linux 编译 | https://github.com/bambulab/BambuStudio/wiki/Linux-Compile-Guide | Linux 构建 |
| Releases | https://github.com/bambulab/BambuStudio/releases | 各版本下载 |
| Issues | https://github.com/bambulab/BambuStudio/issues | 问题追踪、功能讨论 |
| 文档目录 | https://github.com/bambulab/BambuStudio/tree/master/doc | 开发文档 |
| Flathub | https://flathub.org/apps/com.bambulab.BambuStudio | Linux Flatpak 安装 |

## 三、官方下载与帮助（非 GitHub）

| 资源 | 链接 |
|------|------|
| Bambu Studio 下载（国际） | https://bambulab.com/en/download/studio |
| Bambu Studio 下载（中国） | https://bambulab.cn/zh-cn/download/studio |
| 官方 Wiki（软件） | https://wiki.bambulab.com/en/software |
| 官方帮助中心 | https://wiki.bambulab.com/ |

## 四、生态切片软件（同源/分支）

这些项目与 Bambu Studio 同源或互为分支，经常互相移植功能，定位问题时常需交叉参考。

| 项目 | 地址 | 与 Bambu Studio 的关系 |
|------|------|----------------------|
| **OrcaSlicer** | https://github.com/SoftFever/OrcaSlicer | 基于 BambuStudio 的开源分支，功能更激进，跨品牌。Bambu Studio 会从其回移植功能（如 FuzzySkin NoiseTypes） |
| **PrusaSlicer** | https://github.com/prusa3d/PrusaSlicer | Bambu Studio 的**上游**。理解 modifier/infill 底层架构必看 |
| SuperSlicer | https://github.com/supermerill/SuperSlicer | PrusaSlicer 分支，参数最丰富，已停更但仍有参考价值 |
| Slic3r | https://github.com/slic3r/Slic3r | 最终上游，历史参考 |

> **交叉查找技巧**：在 BambuStudio 找不到某功能实现时，去 OrcaSlicer / PrusaSlicer 搜同名文件/关键词，三者 `src/libslic3r/` 结构高度相似。

## 五、社区与第三方资料

| 资源 | 链接 | 说明 |
|------|------|------|
| OpenBambu Wiki | https://wiki.openbambu.org/en/Software | 第三方 Wiki，含插件、预设库 |
| Bambu Studio 预设库指南 | https://blog.csdn.net/gitblog_00189/article/details/147225978 | 预设库使用 |
| OrcaSlicer 预设 | OrcaSlicer 仓库 `resources/` | 打印机/耗材预设参考 |

## 六、代码搜索快捷方式

在 GitHub 上精确搜索 BambuStudio 仓库内代码，直接用 URL：

```
https://github.com/search?q=repo%3Abambulab%2FBambuStudio+<关键词>&type=code
```

常用关键词示例：
- 填充相关：`infill`、`FillRectilinear`、`FillHoneycomb`、`infill_density`、`infill_pattern`
- 修改器相关：`modifier`、`ObjectSettings`、`PartSettings`、`layer_height_ranges`
- G-code 相关：`GCode`、`G2`、`G3`、`arc`、`GCodeViewer`、`flow_rate`
- 流量相关：`flow`、`extrusion_multiplier`、`line_width`
