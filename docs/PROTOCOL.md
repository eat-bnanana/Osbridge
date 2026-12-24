# Osbridge LAN Protocol v1

以 `macos-kit/protocol-contract.json` 为准。

## 发现

- UDP 广播端口：`48922`
- 每 3 秒发送一次 hello
- 12 秒未收到 hello 视为离线，再保留到 24 秒后从列表移除

```json
{
  "type": "osbridge:hello",
  "id": "stable-device-id",
  "name": "MacBook Pro",
  "host": "192.168.1.18",
  "port": 48921,
  "platform": "darwin",
  "at": 1710000000000
}
```

Windows 端 `platform` 使用 `windows`。接收端应兼容字段大小写差异，以及 `port` 用数字或字符串这两种写法。广播时同时发往 `255.255.255.255` 和各网卡的子网广播地址。

## 传输

- TCP 端口：`48921`
- `POST /api/inbox`
- `Content-Type: application/octet-stream`
- 必需请求头：`Content-Length`、`X-File-Name`、`X-Sender`、`X-Sender-Id`
- 文件名使用 URI component 编码
- 拒绝路径穿越
- 单个文件最大 8 GB（`8589934592` 字节）；超出时返回 `413`，`{"ok":false,"error":"too large"}`
- 先写入临时文件，完成后再重命名
- 成功状态码：`201`

```json
{
  "ok": true,
  "name": "project.zip",
  "size": 1048576
}
```

多文件按队列逐个 POST。文件名只保留最后一段，例如 `Docs/a.txt` 会保存为 `a.txt`。只接受局域网和本机回环连接。接收端默认需要确认，开启自动接收后会直接保存来自已发现设备的文件。

发送剪切板不新增接口。文本、图片和 PDF 会先落成普通文件，再按上面的收件接口发送；Finder 中复制的文件则直接按原文件发送。

## 聊天

- TCP 端口：`48921`
- `POST /api/chat`
- `Content-Type: application/json`
- 成功状态码：`200`
- 文本最长 4000 字，可包含表情
- 只接受局域网和本机回环连接
- 可选字段 `recipientId`：有值时表示私聊，只应发给该设备；接收端若发现目标不是本机则忽略

```json
{
  "type": "osbridge:chat",
  "id": "message-id",
  "senderId": "stable-device-id",
  "senderName": "MacBook Pro",
  "text": "hello 😀",
  "at": 1710000000000,
  "recipientId": "optional-target-device-id"
}
```

没有 `recipientId` 时，发送端会把同一条消息 POST 给当前在线的附近设备。有 `recipientId` 时只 POST 给对应设备。接收端按 `id` 去重。
