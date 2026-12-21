# Osbridge macOS 生成包

这份资料用于生成 Osbridge 的 macOS 客户端。它包含产品功能文档、SwiftUI 界面规范、设计令牌和可直接复用的 SVG 素材。

## 推荐实现

- 使用 Swift 5.9 与 SwiftUI
- 最低支持 macOS 13 Ventura
- 使用 `NWConnection` 与 `NWListener` 负责 TCP 文件传输
- 使用 `NWConnectionGroup` 或 `NWBrowser` 负责 Bonjour 发现
- 使用 `UserNotifications` 显示发送和接收通知
- 使用 `FileManager` 保存接收文件和传输记录

## 素材使用

`assets/osbridge-app-icon.svg` 可导出为 AppIcon 的 1024×1024 主图。

`assets/osbridge-mark.svg` 用于菜单栏、窗口标题和设置页。

`assets/network-orbit.svg` 用于概览页准备就绪卡片的装饰。

`assets/empty-devices.svg` 用于附近设备为空时的空状态。

`assets/connected-status.svg` 用于连接状态和网络已连接图示。

`assets/file-transfer.svg` 用于发送文件页或接收完成页的插图。

素材是矢量 SVG，颜色和尺寸可以在 SwiftUI 中重新配置，不需要位图依赖。

## 交付目标

macOS 客户端需要与 Windows 端共享 Osbridge 协议。设备发现包、TCP 端口、接收接口和文件名处理规则请以 `docs/macos功能文档.md` 为准。
