# Osbridge

Osbridge 是局域网文件传输工具。当前仓库是按 `macos-kit` 实现的 macOS 客户端。

## 运行

```bash
./Scripts/build-app.sh
open dist/Osbridge.app
```

首次启动时如果系统询问局域网权限，请选择允许。

开发调试：

```bash
swift build --disable-sandbox
.build/debug/Osbridge --self-test
```

## 协议

- 设备发现：UDP `48922`
- 文件接收：TCP `48921`，`POST /api/inbox`

详见 [docs/PROTOCOL.md](docs/PROTOCOL.md) 和 [macos-kit/protocol-contract.json](macos-kit/protocol-contract.json)。

Windows 版请使用 [WINDOWS_PROMPT.md](WINDOWS_PROMPT.md)。
