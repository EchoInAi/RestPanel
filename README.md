# 到点 · RestPanel

[English](docs/英文说明-codex-2026-10-21-v1.0.md) · macOS 13+ · Apple Silicon / Intel · [v1.18](CHANGELOG.md) · [MIT](LICENSE)

到点在 Mac 菜单栏提醒你休息。默认每工作 **30 分钟**，休息 **3 分钟**，提前 1 分钟提醒你收尾。

![多巴胺主题下的到点概览，显示休息倒计时和今日统计](docs/images/到点_中文概览_01.png)

## 怎么用

- **日常办公**　自动监测会扣除连续 2 分钟以上的空闲时间。想分段专注，可以切换到番茄钟。
- **阅读或看视频**　选择「学习 / 视频」，不用键鼠也能持续计时。
- **开会或演示**　选「仅提醒」让桌面保持可用，或开启「暂勿打扰」推迟提醒。

强制休息会覆盖所有屏幕。首次使用请先练习紧急退出，默认**按住 Control + Esc 5 秒**。

到点无需联网或登录，不记录键入内容。设置和统计只保存在本机。

## 主题与界面

默认使用多巴胺。点击调色板切换主题，当前计时会继续。

| 深海蓝 | 纸白 |
| :---: | :---: |
| ![深海蓝主题的环形倒计时](docs/images/到点_深海蓝_04.png) | ![纸白主题的倒计时与统计文件夹](docs/images/到点_纸白_05.png) |

[偏好设置](docs/images/到点_偏好设置_06.png) · [休息画面](docs/images/到点_休息画面_02.png)

## 从源码安装

需要 Swift 5.9+ 和 Xcode 或 Apple 命令行工具。当前构建使用临时签名，尚未通过 Apple 公证。

```bash
git clone https://github.com/EchoInAi/RestPanel.git
cd RestPanel
bash scripts/build-app.sh
open dist
```

解压 ZIP，把 `到点.app` 拖到「应用程序」。打开后点击「开始自动监测」，选择休息方式。

[更新记录](CHANGELOG.md) · [参与开发](CONTRIBUTING.md) · [反馈问题](https://github.com/EchoInAi/RestPanel/issues)
