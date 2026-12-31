<p align="center">
  <img src="resources/AppIcon.svg" alt="" width="84">
</p>
<h1 align="center">到点 · RestPanel</h1>

<p align="center">
  常驻 Mac 菜单栏的休息提醒。默认每工作 <strong>30 分钟</strong>，休息 <strong>3 分钟</strong>，提前 1 分钟提醒你收尾。
</p>

<p align="center">
  <strong><a href="https://github.com/EchoInAi/RestPanel/releases/download/v1.19/RestPanel-v1.19-macOS-universal.zip">下载 v1.19 预览版 ↓</a></strong>
  · <a href="#安装和第一次使用">安装说明</a>
  · <a href="https://github.com/EchoInAi/RestPanel/releases/tag/v1.19">发布说明与校验值</a>
  · <a href="docs/英文说明-codex-2026-10-21-v1.0.md">English</a>
</p>

<p align="center">macOS 13 及以上 · Apple Silicon / Intel 通用 · 中文 / English · MIT</p>

<a name="主题预览"></a>

| 多巴胺（默认） | 双环 |
| :---: | :---: |
| ![多巴胺概览，数字倒计时和彩色插画](docs/images/到点_中文概览_01.png) | ![双环概览，左右表盘分别显示分和秒](docs/images/到点_双环_04.png) |
| ![多巴胺休息画面，闭眼插画和三分钟倒计时](docs/images/到点_多巴胺休息_07.png) | ![双环休息画面，两个表盘显示三分钟倒计时](docs/images/到点_休息画面_02.png) |

<p align="center">点右上角的调色板即可切换主题，倒计时不会中断。</p>

## 安装和第一次使用

1. [下载通用安装包](https://github.com/EchoInAi/RestPanel/releases/download/v1.19/RestPanel-v1.19-macOS-universal.zip)，解压后把 `到点.app` 拖入「应用程序」。两个芯片平台用同一个 ZIP，无需安装 Xcode。
2. 打开「到点」，点 **开始自动监测**。第一次可以选「仅提醒」体验，休息时仍能操作电脑。
3. 点 **按此方式开始**。关闭窗口后，菜单栏的闭眼图标旁会显示倒计时。单击回到主窗口，右键可以退出。

**升级到 v1.19** 可以解决偏好设置里下拉菜单打不开的问题。请等当前休息结束，从菜单栏退出旧版，再替换「应用程序」里的「到点」。

> [!IMPORTANT]
> v1.19 预览版使用临时签名，未经 Apple 公证。若 macOS 提示无法验证开发者，请先核对下载来源和发布页的 SHA-256。确认信任后，可参考 [Apple 的说明](https://support.apple.com/zh-cn/guide/mac-help/mh40616/mac)，在「系统设置 → 隐私与安全性」中查看「仍要打开」选项。若校验不符或系统提示恶意软件，请停止安装。

## 今天怎么用？

| 场景 | 在「概览」里这样选 | 到点会怎么做 |
| --- | --- | --- |
| 写代码、做设计，常起身接水 | 周期休息 + 自动监测 | 连续 2 分钟没操作键鼠，会扣掉这段空闲。离开够一次休息的时长，回来就开始新一轮。 |
| 看课、读长文 | 学习 / 视频 | 不操作键鼠也继续计时。锁屏、睡眠或手动暂停期间不累计。 |
| 想专心写完一段文字 | 番茄专注 | 先设时长，再点「开始专注」。默认专注 25 分钟、短休息 5 分钟，每 4 轮长休息 15 分钟。 |
| 开会、投屏演示 | 月亮按钮 → 暂勿打扰 | 继续计时，推迟提醒。勿扰结束后，进入休息前会先提醒你收尾。 |

**两种模式分别保留进度，只有当前模式计时。** 周期休息还剩 12 分钟时切去做一个番茄，切回来仍剩 12 分钟。已暂停的周期会保持暂停。要接着做上次的番茄，点「继续专注」。

点击倒计时旁的时长可以修改参数。改动本轮时长会从头计时，今天的统计会保留。

## 休息时，桌面会发生什么？

点概览右上角的「自动监测」或「学习 / 视频」，打开「休息方式」。计时方式和休息方式可以自由搭配。

- **仅提醒**　后台倒计时，桌面照常可用。
- **可跳过休息**　显示休息画面，有急事时可以跳过。
- **强制休息**　休息画面覆盖所有显示器。首次选择时，需要在普通窗口里练习一次紧急退出。

**紧急退出请同时按住 <kbd>Control</kbd> + <kbd>Esc</kbd> 5 秒**，中途松开会取消。可以在「偏好设置 → 紧急退出快捷键」更换组合并重新练习。

在[偏好设置](docs/images/到点_偏好设置_06.png)里还能更换休息背景、打开悬浮倒计时或设置登录后自动启动。

## 常见问题

<details>
<summary><strong>为什么没看到系统通知？</strong></summary>

在「偏好设置 → 通知状态」点「测试提醒」，这不会触发休息或改变计时。检查 macOS 是否允许到点发送通知，以及系统专注模式有没有隐藏通知。关闭系统通知后仍有应用内提示。

</details>

<details>
<summary><strong>使用时间怎么算？会记录我输入的内容吗？</strong></summary>

自动监测只查询距离上次输入过去了多久。到点不记录键入内容，不读取屏幕画面，无需联网或登录。设置、计时进度、统计和自选壁纸保存在本机的 `~/Library/Application Support/RestPanel/`。

「使用统计」展示近 7 天的数据，可导出 CSV。自然离开和完成休息分开记录。「仅提醒」的倒计时结束也算完成一次休息，无法据此判断你是否离开了屏幕。

</details>

<details>
<summary><strong>如何从旧版本升级？</strong></summary>

等本轮休息结束，从菜单栏退出到点，再将新版本拖到「应用程序」并选择替换。设置和统计保留。原来使用深海蓝或纸白的用户会切换到双环，自选壁纸保持不变。

</details>

## 从源码构建

需要 Swift 5.9 或更新版本，以及 Xcode 或 Apple 命令行工具。项目使用 SwiftUI 和 AppKit，没有第三方 Swift 包依赖。

```bash
git clone https://github.com/EchoInAi/RestPanel.git
cd RestPanel
bash scripts/build-app.sh
open dist
```

构建通用包可改用 `bash scripts/build-app.sh --universal`。测试和安装脚本见[参与开发](CONTRIBUTING.md)。

[更新记录](CHANGELOG.md) · [报告问题](https://github.com/EchoInAi/RestPanel/issues) · [MIT 许可](LICENSE)
