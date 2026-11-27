# Ohmwork iOS（原生 SwiftUI 版）

**交互式电子电路学堂：用可以动手拨弄的仿真学电路** — 100% 纯原生 SwiftUI（零 WebView、零 JS 运行时）重写版。

> 本项目完全基于并致敬开源项目 **[linjiejim/ohmwork](https://github.com/linjiejim/ohmwork)**（在线体验：<https://ohmwork.linjiejim.com>）。衷心感谢原作者 **Lin Jie ([@linjiejim](https://github.com/linjiejim))** 创作并按 MIT 协议开源了如此精良的电子电路课程、矢量实验体系与配音讲解！

---

## 截图预览

<p align="center">
  <img src="docs/images/home_light.png" width="180" alt="首页（浅色）">
  <img src="docs/images/home_dark.png" width="180" alt="首页（深色）">
  <img src="docs/images/lesson_ohms_law.png" width="180" alt="课程阅读与公式排版">
  <img src="docs/images/tool_color_code.png" width="180" alt="电阻色环计算工具">
  <img src="docs/images/symbols.png" width="180" alt="电路符号速查">
</p>

---

## 核心特性

- **100% 原生 SwiftUI 架构**：无 `WKWebView`、无前端运行环境，全部采用 SwiftUI `Canvas`、`TimelineView`、`AVAudioPlayer` 与原生触觉反馈实现。
- **完全离线可用**：内置全套 **4 个阶段、12 章、54 节课程**、结构化公式与 **54 份课前语音动画讲解**（`audio.mp3` + `timing.json`），无网络也可随时学习。
- **96 个原生交互实验台**：完整移植原项目全部 12 个章节的 96 个可动手实验与电路图（涵盖欧姆定律、RC/LC 滤波谐振、二极管/三极管/MOSFET、运放/555、电源、数字逻辑、UART/I²C/SPI 时序、传感器、射频调制与星座图、PCB 叠层与示波器等）。
- **实用工具与速查**：
  - **12 个工程计算器**：色环读数、LED 限流电阻、串并联、欧姆定律与功率、分压器、电池续航、RC/LC、分贝换算、频率波长、ADC 分辨率、555 定时，支持 `4.7k`、`100n`、`4k7` 等工程简写。
  - **符号速查 & 94 条术语表 & 全局搜索**：支持按章节/课程跳转、学习进度记录、浅色/深色主题切换。

---

## 致谢（Acknowledgements）

本项目的全部课程内容、知识体系、电路仿真设计、视觉配色规范与语音讲解均源自 **Lin Jie ([@linjiejim](https://github.com/linjiejim))** 的开源作品：

- 原项目仓库：<https://github.com/linjiejim/ohmwork>
- 在线网页版：<https://ohmwork.linjiejim.com>

在将 Web 版（React + SVG + MDX + KaTeX）重构为原生 iOS 应用的过程中，原项目清晰的模块划分（`curriculum`、`lab`、`widgets`、`films`）、严谨的物理公式与极高水准的交互设计起到了决定性作用。再次向原作者致以诚挚感谢，强烈推荐大家也去 Star 原仓库支持原作者！

---

## 目录结构

```text
OhmworkiOS/
├── project.yml              # XcodeGen 工程配置
├── OhmworkiOS.xcodeproj     # Xcode 工程文件
├── scripts/
│   └── export_ohmwork_data.py  # 从上游 ohmwork 仓库导出课程 JSON 与音频资源的脚本
├── Resources/
│   ├── Assets.xcassets      # App Icon
│   ├── Data/                # curriculum.json、glossary.json、tools.json 与 54 节课程 JSON
│   └── Films/               # 54 节课程配音音频与时间轴数据
├── Sources/
│   ├── Core/                # 主题配色、SI 工程数值格式化、电路数学模型、存储与内容仓库
│   ├── LabKit/              # 原生矢量电路画布、科学曲线图、时序图、LaTeX 公式、音频播放器
│   ├── Features/            # 学习首页/章节/课程阅读、工具箱、符号速查、术语表、搜索、设置
│   └── Widgets/             # 12 个章节全部 96 个原生交互实验组件及注册表
└── Tests/                   # 单元测试（数值、12 项工具计算器、96 组件与 54 课程完整性）
```

---

## 如何编译运行

### 环境要求
- macOS + Xcode 16+（支持 iOS 17.0 及以上系统）
- （可选）[XcodeGen](https://github.com/yonaskolb/XcodeGen)（如需修改 `project.yml` 后重新生成 `.xcodeproj`）

### 在模拟器中运行
```bash
git clone https://github.com/lixwen/ohmwork-ios.git
cd ohmwork-ios
open OhmworkiOS.xcodeproj
```
在 Xcode 顶部选择一个 iPhone 或 iPad 模拟器，按 `⌘R` 即可编译运行。

### 安装到自己的 iPhone 真机
1. 在 Xcode 左侧选中 `OhmworkiOS` 工程 → `Signing & Capabilities`。
2. 在 **Team** 中选择你自己的 Apple ID / Developer Team，并将 **Bundle Identifier** 修改为你自己的唯一标识（例如 `com.yourname.ohmwork`）。
3. 连接 iPhone 并开启开发者模式，按 `⌘R` 运行即可。

### 从上游仓库同步更新课程数据（可选）
将原仓库与本仓库放在同一父目录下，运行导出脚本即可重新生成 `Resources/`：
```bash
python3 scripts/export_ohmwork_data.py
```

---

## 开源协议

本项目基于 [MIT License](LICENSE) 开源。原课程文字、插图与语音内容版权归原作者 [Lin Jie (linjiejim)](https://github.com/linjiejim/ohmwork) 所有，同样按 MIT 协议授权使用与转载，请保留原作者署名。
