# 参与开发

请在修改前说明可复现的问题与期望行为。涉及计时、空闲或睡眠的改动，优先在 `Tests/RestCoreTests` 中添加确定性测试；不要让测试真实锁定桌面。

## 构建与检查

在项目根目录运行。核心测试可使用 Apple 命令行工具，XCTest 需要完整 Xcode，快捷键检查需要图形桌面会话。

```bash
bash scripts/test-core.sh
python3 scripts/check-localization.py
bash scripts/swift-local.sh test
bash scripts/test-shortcut-ui.sh
```

用 `bash scripts/build-app.sh` 构建本机版本，或加 `--universal` 同时支持 Apple Silicon 和 Intel。同一天同一版本的两种构建共用 ZIP 文件名，脚本会保留已有文件。版本取自 `resources/Info.plist`。修改图标后，用完整 Xcode 运行 `bash scripts/compile-icon.sh`。

将下面的路径换成本次生成的通用安装包。两项检查都不会覆盖已安装的应用。

```bash
bash scripts/check-compatibility.sh dist/实际安装包.zip
bash scripts/install-app.sh --check dist/实际安装包.zip
```

本机更新时，去掉第二条命令中的 `--check`。安装器先备份旧版，再替换 `/Applications/到点.app`。请等强制休息结束后再更新。设置和统计保存在 `~/Library/Application Support/RestPanel/`。

从干净的工作区运行 `bash scripts/package-source.sh --public` 可导出当前提交。分发安装包前请阅读[签名与公证指南](docs/发布指南-codex-2026-10-21-v1.1.md)。

## 提交前

提交标题用一句话说明主要改动，例如「保留周期休息的计时进度」。复现步骤、实现细节和测试结果写在正文里。互不相关的改动请分开提交。

涉及 AppKit 窗口、多显示器、Spaces、快捷键或登录启动的修改，需要实机验证。首次测试使用短休息时长，并确认系统强制退出仍可用。不要禁用操作系统的救援入口，不要加入键盘内容采集、截图或遥测。

请勿提交 `.build`、`dist`、个人使用记录、壁纸、Apple 签名证书、GitHub Token、绝对个人路径。

提交前运行 `git diff --cached --check`，核对待提交文件和截图。界面截图请使用独立演示数据。公开源码包由干净工作区的 Git 提交导出，本地完整备份请留在本机。
