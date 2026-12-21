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
