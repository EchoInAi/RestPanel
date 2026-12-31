<p align="center">
  <img src="resources/AppIcon.svg" alt="到点应用图标" width="84">
</p>

<h1 align="center">到点 · RestPanel</h1>

<p align="center">
  <strong>一款懂你工作节奏的 macOS 菜单栏护眼与休息提醒工具</strong>
</p>

<p align="center">
  自动扣除离开电脑的空闲时间 · 看视频不断计时 · 独立番茄钟 · 防锁死全屏休息<br>
  纯原生 SwiftUI 编写，零联网、无账号，所有数据只留在你的 Mac。
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-13%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 13+">
  <img src="https://img.shields.io/badge/Chip-Apple%20Silicon%20%26%20Intel-555555?style=flat-square" alt="Apple Silicon & Intel">
  <img src="https://img.shields.io/badge/SwiftUI-Zero%20Dependencies-F05138?style=flat-square&logo=swift&logoColor=white" alt="SwiftUI Zero Dependencies">
  <img src="https://img.shields.io/badge/Privacy-Offline%20Only-2EA043?style=flat-square" alt="Offline Only">
  <img src="https://img.shields.io/badge/License-MIT-0969DA?style=flat-square" alt="MIT License">
</p>

<p align="center">
  <strong><a href="https://github.com/EchoInAi/RestPanel/releases/download/v1.19/RestPanel-v1.19-macOS-universal.zip">下载 v1.19 通用安装包 ↓</a></strong>
  &nbsp;·&nbsp;
  <a href="#核心功能">核心功能</a>
  &nbsp;·&nbsp;
  <a href="#快速上手">快速上手</a>
  &nbsp;·&nbsp;
  <a href="#常见问题">常见问题</a>
  &nbsp;·&nbsp;
  <a href="https://github.com/EchoInAi/RestPanel/releases/tag/v1.19">发布说明与校验值</a>
  &nbsp;·&nbsp;
  <a href="docs/英文说明-codex-2026-10-21-v1.0.md">English</a>
</p>

<br>

## 界面预览

内置 **多巴胺（默认）** 与 **双环** 两套主题，点右上角调色板随时切换，不中断当前倒计时。

| 多巴胺主题（默认） | 双环主题 |
| :---: | :---: |
| ![多巴胺概览，数字倒计时和彩色插画](docs/images/到点_中文概览_01.png) | ![双环概览，左右表盘分别显示分和秒](docs/images/到点_双环_04.png) |
| <sub>**主界面**：清晰倒计时、快捷控时与今日统计</sub> | <sub>**主界面**：左右双表盘分别显示分和秒</sub> |
| ![多巴胺休息画面，闭眼插画和三分钟倒计时](docs/images/到点_多巴胺休息_07.png) | ![双环休息画面，两个表盘显示三分钟倒计时](docs/images/到点_休息画面_02.png) |
| <sub>**休息画面**：柔和插画陪你让眼睛歇一会儿</sub> | <sub>**休息画面**：安静克制的双表盘倒计时</sub> |

## 核心功能

普通的定时提醒只管闷头倒数：起身倒杯水回来，刚坐下就弹出锁屏；看网课不动鼠标，计时又莫名停了。「到点」针对真实用电脑的场景做了细致处理：

- **默认节奏刚好，提前提醒收尾**：默认每工作 **30 分钟**休息 **3 分钟**，并在进入休息前 **1 分钟**提前预警，让你来得及保存代码或写完当前一句话（所有时长均可点击表盘快速调整）。
- **懂你有没有真正在用电脑**：日常开启「自动监测」，连续 2 分钟无键鼠操作会自动扣掉这段空闲；如果离开时间已经够一次休息，回来会自动开始新一轮。
- **看课追剧不断计时**：切换到「学习 / 视频」模式，即使长时间不碰键鼠也会照常计时；锁屏、睡眠或手动暂停时自动停表。
- **护眼周期 + 番茄专注，进度各自独立**：平时用「周期休息」保护眼睛，需要冲刺任务时切到「番茄专注」（默认 25 分钟专注 / 5 分钟短休 / 每 4 轮 15 分钟长休）。两边互不覆盖——周期休息剩 12 分钟时切去做完番茄，切回来还是 12 分钟。
- **从温和到严格，三档休息自由选**：不想被打断选「仅提醒」，需要弹性选「可跳过休息」，管不住自己就开「强制休息」覆盖全部显示器；开会或投屏时点一下月亮按钮即可开启「暂勿打扰」。
- **强制休息不怕锁死**：首次启用强制休息前，会先在普通窗口里带你安全练习紧急退出（长按 <kbd>Control</kbd> + <kbd>Esc</kbd> 5 秒，松手即取消），并可在设置中更换快捷键及检测冲突。
- **细节可定制**：支持[偏好设置](docs/images/到点_偏好设置_06.png)里的自定义休息壁纸、可拖动悬浮倒计时、登录自启动、中英文双语，以及近 7 天使用统计与 CSV 导出。

## 三步搞懂怎么搭配

「到点」把计时逻辑拆成三个互不干扰的选项，按你当下的状态自由组合即可：

1. **选模式（顶部左侧切换）**：`周期休息`（日常护眼） 或 `番茄专注`（深度任务）
2. **选计时方式（右上角菜单）**：`自动监测`（离开自动扣空闲） 或 `学习 / 视频`（不动键鼠也计时）
3. **选休息方式（右上角子菜单 / 偏好设置）**：`仅提醒`（不遮挡桌面） / `可跳过休息`（全屏但可跳过） / `强制休息`（全屏锁定，可长按快捷键紧急退出）

| 你现在的场景 | 推荐设置 | 实际效果 |
| --- | --- | --- |
| 写代码、做设计、常起身走动 | **周期休息** + **自动监测** | 自动过滤离开时间；自然离开够一次休息，回来直接开始新一轮 |
| 看网课、追剧、读长文 | **周期休息** + **学习 / 视频** | 不操作键鼠也照常计时；锁屏、睡眠或手动暂停时不累计 |
| 专注写文档、集中攻克任务 | **番茄专注** | 先调好时长再点「开始专注」，未完成时可点「继续专注」接着计 |
| 开会、录屏、投屏演示 | 点击 **月亮按钮（暂勿打扰）** | 后台继续计时但推迟弹窗；勿扰结束后先提前提醒，再进入休息 |

> [!TIP]
> 直接点击主界面倒计时下方的时长（如「工作 30 分钟 · 休息 3 分钟」）即可改参数，支持快捷预设。修改本轮时长会重新开始本轮计时，但不会清除今日统计。

## 快速上手

1. **下载并安装**：下载 [v1.19 macOS 通用安装包](https://github.com/EchoInAi/RestPanel/releases/download/v1.19/RestPanel-v1.19-macOS-universal.zip)（同时支持 Apple Silicon 与 Intel，无需 Xcode），解压后将 `到点.app` 拖入「应用程序」。
2. **选择休息方式**：首次打开后点击 **开始自动监测**，按需要选择休息方式（初次体验建议先选「仅提醒」或「可跳过休息」），再点击 **按此方式开始**。
3. **常驻菜单栏运行**：关闭主窗口后，顶部菜单栏的闭眼图标旁会实时显示倒计时。**单击**重新打开主窗口，**右键**退出应用。

<details>
<summary><strong>首次打开时 macOS 提示「无法验证开发者」怎么办？</strong></summary>

v1.19 预览版使用临时签名，尚未经过 Apple 公证。
1. 请先确认安装包来自本仓库 [Releases 页面](https://github.com/EchoInAi/RestPanel/releases/tag/v1.19)，并核对页面提供的 SHA-256 校验值。
2. 确认无误后，可参考 [Apple 官方说明](https://support.apple.com/zh-cn/guide/mac-help/mh40616/mac)，在 **系统设置 → 隐私与安全性** 底部点击 **仍要打开**。
3. 若校验值不符或系统提示恶意软件，请立即停止安装。

</details>

## 隐私与本地数据

- **不监听按键内容，不读取屏幕**：自动监测仅向系统查询「距离上次输入过去了多久」，不会记录你输入了什么，也不需要录屏权限。
- **完全离线，零账号零遥测**：无需登录，不联网，不上传任何使用数据。
- **纯本地存储**：设置、计时进度、近 7 天统计和自定义壁纸全部保存在本机的 `~/Library/Application Support/RestPanel/`。

## 常见问题

<details>
<summary><strong>强制休息时临时有急事，怎么立刻退出？</strong></summary>

同时按住 <kbd>Control</kbd> + <kbd>Esc</kbd> **5 秒**即可紧急退出，中途松开任意键会自动取消，防止误触。你可以在 **偏好设置 → 紧急退出快捷键** 中自定义组合键并随时在普通窗口里练习。

</details>

<details>
<summary><strong>为什么没有收到系统通知？</strong></summary>

打开 **偏好设置 → 通知状态** 点击 **测试提醒**（不会触发休息或影响当前倒计时）。请确认 macOS 已允许「到点」发送通知，并留意系统「专注模式」是否静音了弹窗。即便关闭系统通知，应用内仍会保留提醒横幅。

</details>

<details>
<summary><strong>「使用统计」是怎么计算的？支持导出吗？</strong></summary>

「使用统计」展示近 7 天的使用时长、完成休息、自然休息和紧急退出次数，并支持一键导出 CSV。自然离开与主动完成休息会分开记录；需要注意，「仅提醒」模式倒计时走完也会计入完成休息，应用无法据此判断是否真的离开了屏幕。

</details>

<details>
<summary><strong>如何从旧版本升级？</strong></summary>

等待本轮休息结束后，从菜单栏右键退出旧版，再将新版 `到点.app` 拖入「应用程序」选择替换即可。原有设置、历史统计和自定义休息壁纸都会自动保留。

</details>

## 从源码构建

项目基于原生 **SwiftUI + AppKit** 开发，**无任何第三方 Swift 包依赖**。环境需要 **macOS 13+** 与 **Swift 5.9+**（安装 Xcode 或 Apple Command Line Tools 即可）。

```bash
git clone https://github.com/EchoInAi/RestPanel.git
cd RestPanel
bash scripts/build-app.sh
open dist
```

如需构建同时支持 Apple Silicon 和 Intel 的通用包，可执行 `bash scripts/build-app.sh --universal`。测试与安装脚本说明见 [参与开发](CONTRIBUTING.md)。

---

<p align="center">
  <a href="CHANGELOG.md">更新记录</a>
  &nbsp;·&nbsp;
  <a href="CONTRIBUTING.md">参与开发</a>
  &nbsp;·&nbsp;
  <a href="https://github.com/EchoInAi/RestPanel/issues">问题反馈</a>
  &nbsp;·&nbsp;
  <a href="LICENSE">MIT 许可</a>
</p>
