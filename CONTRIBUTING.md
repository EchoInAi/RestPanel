# 参与开发

请在修改前说明可复现的问题与期望行为。涉及计时、空闲或睡眠的改动，优先在 `Tests/RestCoreTests` 中添加确定性测试；不要让测试真实锁定桌面。

```bash
bash scripts/test-core.sh
bash scripts/build-app.sh
```

涉及 AppKit 窗口、多显示器、Spaces、快捷键或登录启动的修改，需要实机验证。首次测试使用短休息时长，并确认系统强制退出仍可用。不要禁用操作系统的救援入口，不要加入键盘内容采集、截图或遥测。

请勿提交 `.build`、`dist`、个人使用记录、壁纸、Apple 签名证书、GitHub Token、绝对个人路径。

提交前运行 `git diff --cached --check`，核对待提交文件和截图。界面截图请使用独立演示数据。公开源码包由干净工作区的 Git 提交导出，本地完整备份请留在本机。
