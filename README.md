# Tideglass 潮汐

OneMux 做的一套 Codex 桌面主题，附带一个可以放在聊天窗口旁的 macOS 用量面板。白天用暖纸白，晚上用墨蓝和青瓷色。写代码时，你可以看到这次请求用了多少上下文，也可以切到整个会话的累计用量。

![暖纸白桌面配色示意，右侧为原生面板的示例数据](docs/desktop-light.png)

[下载 macOS 安装包](https://github.com/rowanlcky-source/tideglass-for-codex/releases/latest/download/Tideglass-0.1.0-macOS.dmg) · [在线切换深浅配色](https://rowanlcky-source.github.io/tideglass-for-codex/) · [OneMux 官网](https://onemux.net)

## 安装与还原

1. 在 macOS 13 或更高版本打开 DMG，把 **Tideglass** 拖到「应用程序」。安装包同时包含 Apple 芯片和 Intel 版本，已通过 Apple 公证。
2. 打开 Tideglass，点 **应用主题**，保存好工作并重新打开 Codex。浅色和深色主题会随 Codex 当前的外观设置切换。面板跟随 macOS 的外观模式。
3. 把面板拖到顺手的位置。右上角的 **···** 可以切换置顶或 **还原原来的外观**。还原后重新打开 Codex，再退出或移走 Tideglass 即可。

Tideglass 通过桌面应用的配置接口写入两组界面色和代码配色。首次应用时，它会在用户的 Application Support 目录保存这四项的原值，方便还原。会话区、侧栏与输入框采用 Codex 自身的布局。README 中的桌面布局是配色示意，右侧展示真实面板的演示数据。

**只想用配色**？在支持导入主题的 Codex 版本中，分别在外观设置的浅色和深色主题下，导入 [浅色主题串](themes/light.txt) 和 [深色主题串](themes/dark.txt)。

## 怎样读用量

- **上下文余量**按最后一次请求的输入和会话记录里的上下文容量计算。曲线展示最近最多 32 个采样的上下文占用比例。部分记录缺少容量时，余量显示为 `—`。
- **本次请求 / 会话累计**切换 Token 分布的统计范围。缓存命中包含在输入里，推理包含在输出里。
- 面板每秒查看会话记录的变化。Codex 写入新的用量记录后，数字才会更新。底部的时间来自用量记录。
- 多个对话同时运行时，面板跟踪最近写入的本地会话，每四秒重新识别一次。底部显示会话 ID 的最后八位。没有本地用量记录时显示等待状态。
- 面板在本机处理会话日志，界面展示数值、记录时间和会话短 ID。Tideglass 没有遥测、远程调试服务或账户系统。

## 开发

应用使用 SwiftUI、AppKit 和 Foundation。安装 Xcode 后运行 `./scripts/build.sh`，产物是 `dist/Tideglass.app`。本地构建默认采用临时签名，公开发行包由开发者签名。`scripts/themes.py` 可重新生成导入主题串。

```sh
mkdir -p .build
xcrun swiftc Sources/Usage.swift tests/UsageChecks.swift -o .build/test-usage
.build/test-usage
```

`docs/index.html` 可以在本地浏览器切换两个配色。当前版本在 Apple 芯片 Mac 上运行验证，Intel 版本已编译进同一可执行文件。本项目独立开发，与 OpenAI 无隶属关系。代码和主题采用 [MIT 许可](LICENSE)。
