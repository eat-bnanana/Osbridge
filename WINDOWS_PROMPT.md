# Windows 版生成提示词

请生成 Osbridge 的 Windows 客户端，必须与当前 macOS 版互通。协议以仓库中的 `macos-kit/protocol-contract.json` 和 `docs/PROTOCOL.md` 为准，不要改端口、字段或接口。

## 必须实现

1. UDP 48922 广播发现，hello 包字段：`type/id/name/host/port/platform/at`
2. `platform` 写 `windows`，每 3 秒广播一次，12 秒无心跳视为离线
3. TCP 48921 提供 `POST /api/inbox`
4. 请求头必须包含 `Content-Length`、`X-File-Name`、`X-Sender`、`X-Sender-Id`
5. 文件名 URI 编码，拒绝路径穿越，流式写入临时文件后再重命名
6. 成功返回 201 和 `{ok,name,size}`
7. 支持多文件队列发送、历史记录、系统通知、保存目录设置
8. 界面使用紫色主色 `#6B5CE7`，中文文案
9. UI 素材使用 `macos-kit/assets` 与 `UI素材/kit`

## 联调

Mac 与 Windows 连接同一局域网后，双方应互相发现，并能双向发送文件。Windows 防火墙需放行 UDP 48922 和 TCP 48921。
