# Windows 版生成 / 优化提示词

请按当前 macOS **1.3.0** 优化或生成 Osbridge 的 Windows 客户端，必须与 Mac 互通。

完整功能、页面、文案、验收和优化清单见 [docs/windows功能文档.md](docs/windows功能文档.md)。  
协议以 [macos-kit/protocol-contract.json](macos-kit/protocol-contract.json) 和 [docs/PROTOCOL.md](docs/PROTOCOL.md) 为准，不要改端口、字段或接口。

## 必须实现

1. UDP 48922 广播发现，hello 包字段：`type/id/name/host/port/platform/at`
2. `platform` 写 `windows`，每 3 秒广播一次，12 秒无心跳视为离线，24 秒后从列表移除
3. TCP 48921 提供 `POST /api/inbox`
4. 请求头必须包含 `Content-Length`、`X-File-Name`、`X-Sender`、`X-Sender-Id`
5. 文件名 URI 编码，拒绝路径穿越，流式写入临时文件后再重命名
6. 单个文件最大 8 GB；超出时返回 413 和 `{ok:false,error:"too large"}`
7. 成功返回 201 和 `{ok,name,size}`
8. 支持多文件队列发送、拖拽添加、历史记录、系统通知、保存目录设置
9. 聊天消息可带可选字段 `recipientId`；有值时表示私聊，目标不是本机则忽略。文本可包含表情
10. 默认每次确认接收；可开启自动接收；同名文件可覆盖或保留两个文件
11. 删除本地文件后提示成功或失败，并在记录上标记「本地文件已删除」
12. 启动时和设置页可从 GitHub Releases 检查更新
13. 界面支持中文 / English，可跟随系统
14. 防火墙拦截后可再次检测，并打开放行设置
15. 界面主色对齐当前 macOS 版蓝色，不要再用旧稿紫色 `#6B5CE7`
16. UI 素材使用 `UI素材/` 中的 PNG，图标可从 `app-icon.png` 导出 `.ico`

## 联调

Mac 与 Windows 连接同一局域网后，双方应互相发现，并能双向发送文件。Windows 防火墙需放行 UDP 48922 和 TCP 48921。
