<p align="center">
  <img src="docs/images/app-icon.png" alt="Osbridge 图标" width="128" height="128">
</p>

<h1 align="center">Osbridge</h1>

<p align="center">
  局域网文件传输工具。Mac 与 Windows 之间直接互传文件，不经过网盘，也不上传到第三方服务器。(不定时更新)
</p>

<p align="center">
  <a href="https://github.com/eat-bnanana/Osbridge/releases/latest">
    <img src="https://img.shields.io/github/v/release/eat-bnanana/Osbridge?label=Release&color=147AF2" alt="Release">
  </a>
  <img src="https://img.shields.io/badge/macOS-14%2B-111111?logo=apple&logoColor=white" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-5.9%2B-F05138?logo=swift&logoColor=white" alt="Swift">
  <img src="https://img.shields.io/badge/protocol-osbridge--lan--v1-6B5CE7" alt="Protocol">
  <a href="CHANGELOG.md">
    <img src="https://img.shields.io/badge/changelog-1.7.1-2CB574" alt="Changelog">
  </a>
</p>

<p align="center">
  <a href="#下载">下载</a> ·
  <a href="#功能">功能</a> ·
  <a href="#快速开始">快速开始</a> ·
  <a href="#使用说明">使用说明</a> ·
  <a href="#界面">界面</a> ·
  <a href="CHANGELOG.md">更新日志</a> ·
  <a href="docs/PROTOCOL.md">协议</a>
</p>

---

## 简介

Osbridge 面向同一 Wi-Fi 或有线网络里的电脑。打开应用后，它会自动发现附近设备；选中对方、拖入文件，就可以开始传输。

当前仓库提供 **macOS 客户端**。Windows 客户端按同一套协议实现后，即可与 Mac 互相发现并双向传文件。协议细节见 [docs/PROTOCOL.md](docs/PROTOCOL.md)。

## 功能

- **自动发现设备**：UDP 广播查找附近的 Mac / Windows 设备
- **多文件发送**：一次选择多个文件，按队列依次发送
- **发送剪切板**：读取当前剪切板中的文本、图片、PDF 或文件，发送给指定设备
- **聊天室**：进入局域网聊天室，向附近设备发送文字和表情
- **设备私聊**：点选一台设备单独聊天，消息只发给对方
- **Finder 拖拽**：把文件拖进窗口即可加入发送队列
- **传输进度**：显示进度、速度和剩余时间
- **完成提醒**：发送完成后窗口顶部会提示结果，并可打开传输记录；接收完成后会提示文件已保存，可直接打开所在文件夹。系统通知可用时也会弹出通知，通知不可用时会播放提示音
- **接收确认**：默认每次确认；也可开启自动接收
- **文件大小限制**：单个文件最大 8 GB，超出后无法加入发送队列，接收端也会拒绝。拖入文件夹或一次加入 20 个及以上文件时，会提示先打成压缩包
- **接收后打开目录**：文件保存后可直接打开所在文件夹，不必再自己去找
- **传输记录**：查看历史，打开文件夹，或重新发送
- **删除反馈**：删除本地文件后会提示结果，并在记录上标记已删除
- **本机设置**：设备名称、保存位置、外观、语言、开机启动、菜单栏常驻
- **检查更新**：启动时和设置页可从 GitHub Releases 检查新版本
- **中英双语**：界面可跟随系统，或固定使用中文 / English
- **局域网权限**：未允许时可在设置中重新申请本地网络访问
- **局域网传输**：文件只在本地网络中传递

<p align="center">
  <img src="docs/images/screenshot-overview.jpg" alt="Osbridge 概览页" width="860">
</p>

## 下载

前往 [Releases](https://github.com/eat-bnanana/Osbridge/releases/latest) 下载最新的 macOS 安装包。

1. 下载 `Osbridge-1.7.1-macOS.zip`
2. 解压后把 `Osbridge.app` 拖到「应用程序」
3. 首次打开时，如果系统提示无法验证开发者，请在 Finder 中右键应用，选择「打开」
4. 系统询问局域网权限时，选择允许；如果之前没有允许，可在设置中重新申请

当前安装包使用本地签名，适合个人安装和局域网试用。

## 快速开始

需要：

- macOS 14 或更高版本
- Xcode Command Line Tools，或完整 Xcode
- Swift 5.9 及以上

从源码构建并运行：

```bash
git clone https://github.com/eat-bnanana/Osbridge.git
cd Osbridge
./Scripts/build-app.sh
open dist/Osbridge.app
```

开发调试：

```bash
swift build --disable-sandbox
.build/debug/Osbridge --self-test
swift test --disable-sandbox
```

## 使用说明

1. 两台电脑连接到同一个局域网。
2. 两边都打开 Osbridge。
3. 在「发送文件」中选择对方设备。
4. 添加文件，点击「开始发送」。也可以读取当前剪切板，发送给已选设备。单个文件不能超过 8 GB；文件夹和大量小文件建议先打成压缩包。
5. 接收方确认后，文件会保存到设定目录。默认目录是 `~/Downloads/Osbridge`。发送或接收完成后，窗口顶部会显示提醒。
6. 打开「聊天室」，可以给所有在线设备发文字或表情；点选某一台设备后，可以单独私聊。

如果一直看不到对方设备，请检查：

- 两台电脑是否在同一网络，且没有开启访客网络隔离
- 系统是否已允许 Osbridge 访问局域网；如果之前拒绝了，可在设置中重新申请
- 防火墙是否放行 UDP `48922` 和 TCP `48921`

## 界面

应用主窗口分为五个页面：

| 页面 | 作用 |
| --- | --- |
| 概览 | 查看网络状态、附近设备和最近传输 |
| 发送文件 | 选择接收设备，添加文件或发送剪切板 |
| 聊天室 | 进入局域网聊天室，群发或与指定设备私聊，并可发送表情 |
| 传输记录 | 查看发送和接收历史 |
| 设置 | 管理本机名称、保存位置和接收偏好 |

<p align="center">
  <img src="docs/images/screenshot-send.jpg" alt="发送文件页" width="860">
</p>

<p align="center">
  <img src="docs/images/screenshot-history.jpg" alt="传输记录页" width="860">
</p>

<p align="center">
  <img src="docs/images/screenshot-settings.jpg" alt="设置页" width="860">
</p>

## 协议

Osbridge 使用局域网协议 `osbridge-lan-v1`：

| 用途 | 端口 / 接口 |
| --- | --- |
| 设备发现 | UDP `48922` |
| 文件接收 | TCP `48921`，`POST /api/inbox` |
| 聊天消息 | TCP `48921`，`POST /api/chat` |

设备每 3 秒广播一次 hello。超过 12 秒没有心跳会标记为离线。文件名使用 URI 编码，接收端会拒绝路径穿越，并先写入临时文件再保存。单个文件最大 8 GB，超出时接收端返回 `413`。

完整约定：

- [docs/PROTOCOL.md](docs/PROTOCOL.md)
- [macos-kit/protocol-contract.json](macos-kit/protocol-contract.json)

Windows 客户端实现说明见 [docs/windows功能文档.md](docs/windows功能文档.md) 和 [WINDOWS_PROMPT.md](WINDOWS_PROMPT.md)。

## 项目结构

```text
Osbridge/
├── Sources/Osbridge/     macOS 客户端源码
├── Tests/                协议与文件名处理测试
├── Scripts/              构建和启动脚本
├── docs/                 协议、功能文档和 README 截图
├── macos-kit/            界面规范、设计令牌和协议契约
├── UI素材/               图标与插画原图
├── CHANGELOG.md          版本说明
└── README.md
```

## 版本

当前版本是 **1.7.1**。各版本变化见 [CHANGELOG.md](CHANGELOG.md)，安装包见 [Releases](https://github.com/eat-bnanana/Osbridge/releases)。

## 文档

- [更新日志](CHANGELOG.md)
- [局域网协议](docs/PROTOCOL.md)
- [macOS 功能文档](docs/macos功能文档.md)
- [Windows 功能文档](docs/windows功能文档.md)
- [Windows 版实现提示](WINDOWS_PROMPT.md)

## 许可

本仓库目前未附加开源许可证。如需二次分发或修改后再发布，请先与仓库作者确认。
