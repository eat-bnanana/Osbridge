# macOS 生成提示词

请生成一个名为 Osbridge 的 macOS 原生客户端，使用 SwiftUI、Swift 5.9 和 macOS 13+ SDK。不要使用 Electron、网页壳或第三方 UI 框架。

界面需要接近 macOS 原生应用，使用浅色半透明窗口、系统字体、红黄绿交通灯、208px 侧边栏、紫色主色和圆角卡片。页面包含概览、发送文件、传输记录和设置。支持 Finder 拖拽、NSOpenPanel 选择多个文件、设备卡片选择、传输进度、接收通知、历史记录和保存位置设置。

局域网协议必须兼容 `docs/macos功能文档.md` 和 `protocol-contract.json`。设备发现使用 UDP 48922 广播，文件接收使用 TCP 48921 的 `POST /api/inbox`。文件名通过 `X-File-Name` 传递，发送方通过 `X-Sender` 传递。传输必须使用流式读写，避免把大文件一次性加载到内存。

请优先实现可运行的 MVP，先完成设备发现、单文件和多文件发送、文件接收、通知、历史记录和设置。错误提示使用文档中的中文文案。素材从 `assets` 目录引用。
