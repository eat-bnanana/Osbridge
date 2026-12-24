import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case zhHans = "zh-Hans"
    case english = "en"

    var id: String { rawValue }

    var resolved: ResolvedLanguage {
        switch self {
        case .system:
            return ResolvedLanguage.systemDefault
        case .zhHans:
            return .zhHans
        case .english:
            return .english
        }
    }
}

enum ResolvedLanguage: String, Hashable {
    case zhHans
    case english

    static var systemDefault: ResolvedLanguage {
        let preferred = Locale.preferredLanguages.first ?? Locale.current.identifier
        return preferred.lowercased().hasPrefix("zh") ? .zhHans : .english
    }

    var locale: Locale {
        switch self {
        case .zhHans: return Locale(identifier: "zh-Hans")
        case .english: return Locale(identifier: "en")
        }
    }
}

enum LanguageStore {
    private static let lock = NSLock()
    private static var preference: AppLanguage = .system

    static var currentPreference: AppLanguage {
        lock.lock()
        defer { lock.unlock() }
        return preference
    }

    static var resolved: ResolvedLanguage {
        currentPreference.resolved
    }

    static func setPreference(_ language: AppLanguage) {
        lock.lock()
        preference = language
        lock.unlock()
    }
}

struct L10n {
    let language: ResolvedLanguage

    static var current: L10n {
        L10n(language: LanguageStore.resolved)
    }

    var locale: Locale { language.locale }

    func pick(_ zh: String, _ en: String) -> String {
        language == .zhHans ? zh : en
    }

    // MARK: - Navigation

    var overview: String { pick("概览", "Overview") }
    var sendFiles: String { pick("发送文件", "Send") }
    var chatRoom: String { pick("聊天室", "Chat") }
    var privateChat: String { pick("私聊", "Direct") }
    var history: String { pick("传输记录", "History") }
    var settings: String { pick("设置", "Settings") }

    // MARK: - Appearance / language

    var followSystem: String { pick("跟随系统", "Follow System") }
    var light: String { pick("浅色", "Light") }
    var dark: String { pick("深色", "Dark") }
    var languageChinese: String { "中文" }
    var languageEnglish: String { "English" }

    // MARK: - Devices / transfer

    var unknownPlatform: String { pick("未知系统", "Unknown") }
    var queued: String { pick("等待发送", "Queued") }
    var transferring: String { pick("传输中", "Transferring") }
    var waitingForAccept: String { pick("等待对方接收", "Waiting for accept") }
    var completed: String { pick("已完成", "Completed") }
    var failed: String { pick("失败", "Failed") }
    var cancelled: String { pick("已取消", "Cancelled") }
    var online: String { pick("在线", "Online") }
    var offline: String { pick("离线", "Offline") }
    var connected: String { pick("已连接", "Connected") }
    var notReady: String { pick("未就绪", "Not ready") }
    var scanning: String { pick("扫描中", "Scanning") }
    var disconnected: String { pick("未连接", "Disconnected") }

    var networkConnected: String { pick("局域网已连接", "Local network connected") }
    var networkScanning: String { pick("正在扫描设备", "Scanning for devices") }
    var networkOffline: String { pick("未连接网络", "Offline") }
    var networkDiscoveryFailed: String { pick("发现服务未启动", "Discovery unavailable") }
    var networkPermissionDenied: String { pick("需要局域网权限", "Local network access needed") }

    func remainingSeconds(_ value: Int) -> String {
        pick("剩余 \(value) 秒", "\(value) sec left")
    }

    func remainingMinutes(_ value: Int) -> String {
        pick("剩余 \(value) 分钟", "\(value) min left")
    }

    func nearbyDeviceCount(_ count: Int) -> String {
        if language == .zhHans {
            return "\(count) 台附近设备"
        }
        return count == 1 ? "1 nearby device" : "\(count) nearby devices"
    }

    func deviceAccessibility(name: String, platform: String, online: Bool) -> String {
        let status = online ? self.online : offline
        return pick("\(name)，\(platform)，\(status)", "\(name), \(platform), \(status)")
    }

    // MARK: - Errors / copy

    var invalidFileName: String { pick("文件名不合法，已拒绝保存。", "Invalid file name. The file was not saved.") }
    var noDevice: String { pick("请先选择一台附近设备。", "Select a nearby device first.") }
    var noFiles: String { pick("请先添加要发送的文件。", "Add files to send first.") }
    var noSendableFiles: String { pick("没有可发送的文件", "No files to send") }
    var emptyClipboard: String { pick("剪切板是空的，请先复制文本、图片或文件。", "The clipboard is empty. Copy text, an image, or files first.") }
    var unsupportedClipboard: String { pick("当前剪切板内容无法发送，请复制文本、图片、PDF 或文件。", "This clipboard content cannot be sent. Copy text, an image, a PDF, or files.") }
    var emptyChat: String { pick("请先输入要发送的消息。", "Enter a message first.") }
    var chatTooLong: String { pick("消息太长，请缩短后再发送。", "The message is too long. Shorten it and try again.") }
    var chatUnsupported: String { pick("对方还不支持聊天室。", "The other device does not support chat yet.") }
    var chatSendFailed: String { pick("消息发送失败，请检查网络后重试。", "The message could not be sent. Check the network and try again.") }
    var noNetwork: String { pick("当前没有可用的网络连接，请连接 Wi-Fi 或以太网。", "No network connection. Connect to Wi-Fi or Ethernet.") }
    var noDevices: String { pick("暂未发现其他设备，请确认两台电脑连接同一个网络。", "No other devices found. Make sure both computers are on the same network.") }
    var deviceOffline: String { pick("目标设备已离线，请重新选择设备。", "The destination device is offline. Select a device again.") }
    var firewall: String { pick("Osbridge 无法通过局域网通信，请在系统设置中允许网络访问。", "Osbridge cannot communicate on the local network. Allow network access in System Settings.") }
    var fileMissing: String { pick("文件已被移动或删除，请重新选择。", "The file was moved or deleted. Select it again.") }
    var nameConflict: String { pick("目标文件夹中已有同名文件，请选择覆盖或保留两个文件。", "A file with the same name already exists. Overwrite it or keep both files.") }
    var sendFailed: String { pick("传输中断，请检查网络后重试。", "Transfer interrupted. Check the network and try again.") }
    var diskFull: String { pick("目标设备没有足够的存储空间。", "The destination device does not have enough storage.") }
    var noPermission: String { pick("Osbridge 没有访问该文件夹的权限，请在系统设置中授权。", "Osbridge does not have permission to access this folder. Grant access in System Settings.") }
    var discoveryFailed: String { pick("发现服务未启动", "Discovery unavailable") }
    var receiveFailed: String { pick("接收文件失败。", "Failed to receive the file.") }
    var waitingDevices: String { pick("正在等待附近设备上线", "Waiting for nearby devices") }
    var transferRejected: String { pick("对方拒绝了这次传输。", "The other device declined this transfer.") }
    var sendCancelled: String { pick("已取消发送。", "Sending was cancelled.") }
    var acceptTimedOut: String { pick("对方长时间未接收，发送已停止。", "The other device did not accept in time. Sending stopped.") }
    func fileTooLarge(_ limit: String) -> String {
        pick(
            "单个文件不能超过 \(limit)，请拆分后再发送。",
            "A single file cannot exceed \(limit). Split it and try again."
        )
    }
    func oversizedFilesRejected(_ count: Int, limit: String) -> String {
        if language == .zhHans {
            return count == 1
                ? "有 1 个文件超过 \(limit)，已跳过。请拆分后再发送。"
                : "有 \(count) 个文件超过 \(limit)，已跳过。请拆分后再发送。"
        }
        return count == 1
            ? "1 file exceeds \(limit) and was skipped. Split it and try again."
            : "\(count) files exceed \(limit) and were skipped. Split them and try again."
    }
    var fileSizeLimitHint: String {
        pick(
            "单个文件最大 \(OsbridgeProtocol.maxFileSizeText)。文件夹和大量小文件建议先打成压缩包。",
            "Each file can be up to \(OsbridgeProtocol.maxFileSizeText). Pack folders and many small files into an archive first."
        )
    }
    var folderExpandedHint: String {
        pick(
            "文件夹已展开为其中的文件，会逐个发送。文件较多时建议先打成压缩包。",
            "The folder was expanded into its files and will be sent one by one. Pack it into an archive if it contains many files."
        )
    }
    var archiveRecommendedHint: String {
        pick(
            "当前队列文件较多。打成一个压缩包后发送，对方只需确认一次。",
            "This queue has many files. Pack them into one archive so the other device only needs to confirm once."
        )
    }
    var receiveTimedOut: String { pick("接收确认已超时，已自动拒绝。", "The receive request timed out and was declined.") }
    var senderCancelledTransfer: String { pick("对方已取消发送。", "The other device cancelled the transfer.") }
    var updateCheckFailed: String { pick("暂时无法检查更新，请稍后重试。", "Unable to check for updates. Try again later.") }
    var updateAvailableTitle: String { pick("发现新版本", "Update available") }
    var updateUpToDate: String { pick("当前已是最新版本", "You're up to date") }
    var updateChecking: String { pick("正在检查更新…", "Checking for updates…") }

    func updateAvailable(_ version: String) -> String {
        pick("发现新版本 \(version)", "Update available: \(version)")
    }

    func updatePrompt(latest: String, current: String) -> String {
        pick(
            "Osbridge \(latest) 已发布，当前版本是 \(current)。是否前往 GitHub 下载？",
            "Osbridge \(latest) is available. You are on \(current). Open GitHub to download?"
        )
    }

    // MARK: - Status

    var startingServices: String { pick("正在启动局域网服务…", "Starting local network services…") }
    var listening: String { pick("Osbridge 正在局域网内监听", "Osbridge is listening on the local network") }
    var servicesStopped: String { pick("已停止局域网服务", "Local network services stopped") }

    // MARK: - Overview

    var heroTitle: String { pick("文件，直接抵达。", "Files, delivered directly.") }
    func localAddress(ip: String, port: UInt16) -> String {
        pick("本机地址 \(ip)  ·  端口 \(port)", "Local address \(ip)  ·  Port \(port)")
    }
    var nearbyDevices: String { pick("附近设备", "Nearby devices") }
    var recentTransfers: String { pick("最近传输", "Recent transfers") }
    var viewAll: String { pick("查看全部", "View all") }
    var noTransfersYet: String { pick("还没有传输记录", "No transfers yet") }
    var lookingForDevices: String { pick("正在寻找附近设备", "Looking for nearby devices") }
    var lookingForDevicesHint: String {
        pick(
            "请确认其他电脑已打开 Osbridge，并连接到同一局域网。",
            "Make sure the other computer has Osbridge open and is on the same local network."
        )
    }
    var scanAgain: String { pick("重新扫描", "Scan again") }
    var localNetworkPermissionTitle: String { pick("需要允许局域网访问", "Allow local network access") }
    var localNetworkPermissionHint: String {
        pick(
            "Osbridge 需要局域网权限才能搜索附近设备并传输文件。如果之前没有允许，可以再次申请。",
            "Osbridge needs local network access to find nearby devices and transfer files. If you declined earlier, you can request it again."
        )
    }
    var localNetworkPermissionDeniedHint: String {
        pick(
            "系统目前未允许 Osbridge 访问局域网，所以无法搜索附近设备。可以再次申请；如果系统不再弹出询问，请在系统设置中打开开关。较新的 macOS 也可以先把 Osbridge 从列表中移除，再回到应用重新申请。",
            "macOS is currently blocking Osbridge from the local network, so nearby devices cannot be found. Request access again. If the system prompt does not appear, turn the switch on in System Settings. On newer macOS versions you can also remove Osbridge from the list, then return here and request again."
        )
    }
    var requestLocalNetworkPermission: String { pick("申请局域网权限", "Request local network access") }
    var requestLocalNetworkPermissionAgain: String { pick("重新申请权限", "Request again") }
    var requestingLocalNetworkPermission: String { pick("正在申请…", "Requesting…") }
    var openLocalNetworkSettings: String { pick("打开系统设置", "Open System Settings") }
    var localNetworkPermissionGranted: String { pick("已允许访问局域网", "Local network access allowed") }
    var localNetworkPermissionUnknown: String { pick("尚未确认局域网权限", "Local network access not confirmed yet") }
    var localNetworkSection: String { pick("局域网权限", "Local network access") }
    var localNetworkSettingsHint: String {
        pick(
            "系统设置路径：隐私与安全性 → 本地网络。打开 Osbridge 的开关后，回到应用即可继续搜索设备。",
            "Go to Privacy & Security → Local Network, turn on Osbridge, then return to the app to keep scanning."
        )
    }

    // MARK: - Send

    var chooseDevice: String { pick("选择设备", "Choose device") }
    var addFiles: String { pick("添加文件", "Add files") }
    func sendTo(_ name: String) -> String { pick("发送到 \(name)", "Send to \(name)") }
    var deviceIsOffline: String { pick("设备已离线", "Device offline") }
    var destinationDevice: String { pick("接收设备", "Destination") }
    var destinationHint: String { pick("选择局域网中的目标设备", "Choose a device on the local network") }
    var lookingForDevicesShort: String { pick("正在寻找设备", "Looking for devices") }
    var lookingForDevicesSendHint: String {
        pick(
            "请在同一局域网内打开 Osbridge。发现设备后会显示在这里。",
            "Open Osbridge on the same local network. Devices will appear here."
        )
    }
    var autoScanning: String { pick("自动扫描中", "Scanning automatically") }
    var waitingForNetwork: String { pick("等待网络连接", "Waiting for network") }
    var addFilesHint: String { pick("拖拽文件或从电脑选择", "Drag files here or choose from this Mac") }
    var chooseFilesAccessibility: String { pick("从电脑中选择文件", "Choose files from this Mac") }
    var dropToAdd: String { pick("松开以添加文件", "Drop to add files") }
    var dragFilesHere: String { pick("拖拽文件到这里", "Drag files here") }
    var dropHint: String { pick("也可以点击上方的 + 选择多个文件", "Or click + above to choose multiple files") }
    func pendingFilesSummary(count: Int, size: String) -> String {
        if language == .zhHans {
            return "\(count) 个文件，共 \(size)"
        }
        return count == 1 ? "1 file, \(size) total" : "\(count) files, \(size) total"
    }
    var readyToSend: String { pick("准备发送", "Ready to send") }
    func willSend(to name: String, count: Int) -> String {
        if language == .zhHans {
            return "将发送到 \(name) · \(count) 个文件"
        }
        let files = count == 1 ? "1 file" : "\(count) files"
        return "Sending to \(name) · \(files)"
    }
    var chooseDeviceToSend: String { pick("选择设备后即可发送文件", "Choose a device to send files") }
    var startSending: String { pick("开始发送", "Send") }
    var sending: String { pick("传输中…", "Sending…") }
    var sendCompleted: String { pick("传输完成", "Sent") }
    var cancelSending: String { pick("取消发送", "Cancel sending") }
    var waitingForAcceptHint: String { pick("文件已发出，正在等待对方确认接收。", "The file was sent. Waiting for the other device to accept.") }

    // MARK: - Chat

    var enterChatRoom: String { pick("进入聊天室", "Enter chat") }
    var chatMembers: String { pick("聊天室成员", "People in chat") }
    var chatConversations: String { pick("会话", "Conversations") }
    var chatYou: String { pick("我", "You") }
    var chatEmptyTitle: String { pick("还没有消息", "No messages yet") }
    var chatEmptyHint: String { pick("进入聊天室后，可以直接给局域网里的设备发文字消息。", "Once you enter the chat room, you can send text messages to devices on the local network.") }
    var privateChatEmptyHint: String { pick("选择一台设备后，可以单独给对方发消息和表情。", "Choose a device to send private messages and emoji.") }
    var chatPlaceholder: String { pick("输入消息，按回车发送", "Type a message and press Return") }
    var privateChatPlaceholder: String { pick("发私信，按回车发送", "Type a private message and press Return") }
    var emojiPicker: String { pick("表情", "Emoji") }
    var moreEmoji: String { pick("更多表情…", "More emoji…") }
    var broadcastChatHint: String { pick("发给当前在线的所有设备", "Send to all online devices") }
    func privateChatWith(_ name: String) -> String {
        pick("与 \(name) 私聊", "Direct chat with \(name)")
    }
    func privateChatNotificationTitle(_ name: String) -> String {
        pick("\(name) 发来私信", "\(name) sent a private message")
    }
    var chatPeerOffline: String { pick("对方当前离线，暂时不能发送。", "The other device is offline. Messages cannot be sent right now.") }
    var sendChat: String { pick("发送", "Send") }
    var chatSending: String { pick("发送中", "Sending") }
    var chatFailed: String { pick("发送失败", "Failed") }
    var chatNoPeers: String { pick("当前没有其他在线设备，消息会先留在本机。", "No other devices are online. The message will stay on this Mac.") }
    var chatPartialFailed: String { pick("部分设备没有收到这条消息。", "Some devices did not receive this message.") }
    func chatMemberCount(_ count: Int) -> String {
        if language == .zhHans {
            return "\(count) 人在聊天室"
        }
        return count == 1 ? "1 person in chat" : "\(count) people in chat"
    }
    var clipboardSection: String { pick("剪切板", "Clipboard") }
    var clipboardHint: String { pick("读取当前剪切板，发送给已选设备", "Read the current clipboard and send it to the selected device") }
    var clipboardEmpty: String { pick("剪切板为空", "Clipboard is empty") }
    var clipboardEmptyHint: String { pick("复制文本、图片、PDF 或文件后，即可发送给指定设备。", "Copy text, an image, a PDF, or files, then send them to a device.") }
    var clipboardUnsupported: String { pick("暂不支持这种剪切板内容", "This clipboard content is not supported") }
    var clipboardUnsupportedHint: String { pick("目前支持文本、图片、PDF，以及在 Finder 中复制的文件。", "Text, images, PDFs, and files copied in Finder can be sent.") }
    var clipboardText: String { pick("文本", "Text") }
    var clipboardImage: String { pick("图片", "Image") }
    var clipboardPDF: String { pick("PDF", "PDF") }
    var clipboardFiles: String { pick("文件", "Files") }
    var refreshClipboard: String { pick("刷新", "Refresh") }
    var sendClipboard: String { pick("发送剪切板", "Send clipboard") }
    var sendClipboardMenu: String { pick("发送剪切板…", "Send Clipboard…") }
    func clipboardFilesSummary(count: Int, size: String) -> String {
        if language == .zhHans {
            return "\(count) 个文件，共 \(size)"
        }
        return count == 1 ? "1 file, \(size)" : "\(count) files, \(size)"
    }
    func clipboardKindTitle(_ kind: ClipboardContentKind) -> String {
        switch kind {
        case .empty: return clipboardEmpty
        case .text: return clipboardText
        case .image: return clipboardImage
        case .pdf: return clipboardPDF
        case .files: return clipboardFiles
        case .unsupported: return clipboardUnsupported
        }
    }

    // MARK: - History

    var historyHint: String { pick("发送和接收记录会保存在本机。", "Sent and received files are stored on this Mac.") }
    var openReceiveFolder: String { pick("打开接收文件夹", "Open received folder") }
    var clearHistory: String { pick("清空记录", "Clear history") }
    var sentTo: String { pick("发送到", "To") }
    var receivedFrom: String { pick("来自", "From") }
    var sendAgain: String { pick("重新发送", "Send again") }
    var showInFinder: String { pick("打开所在文件夹", "Show in Finder") }
    var receivedFileReady: String { pick("文件已保存，可以直接打开所在文件夹。", "The file was saved. You can open its folder now.") }
    var openReceivedFile: String { pick("打开文件", "Open file") }
    var dismissReceivedBanner: String { pick("关闭", "Dismiss") }
    var viewHistory: String { pick("查看记录", "View history") }
    var sentFileReady: String { pick("对方已接收，可以在传输记录中查看。", "The other device received the files. You can review them in History.") }
    func sentToDeviceSummary(device: String, count: Int, size: String) -> String {
        if language == .zhHans {
            return count == 1
                ? "已发送到 \(device) · 1 个文件，共 \(size)"
                : "已发送到 \(device) · \(count) 个文件，共 \(size)"
        }
        let files = count == 1 ? "1 file" : "\(count) files"
        return "Sent to \(device) · \(files), \(size)"
    }
    func sentFilesToDevice(count: Int, device: String) -> String {
        if language == .zhHans {
            return "已向 \(device) 发送 \(count) 个文件"
        }
        return count == 1 ? "1 file was sent to \(device)" : "\(count) files were sent to \(device)"
    }
    var deleteRecord: String { pick("删除记录", "Delete record") }
    var deleteLocalFile: String { pick("删除本地文件", "Delete local file") }
    var localFileDeleted: String { pick("本地文件已删除", "Local file deleted") }
    var deleteLocalFileSucceeded: String { pick("本地文件已删除。", "The local file was deleted.") }
    var deleteLocalFileFailed: String { pick("无法删除本地文件，请检查权限后重试。", "Unable to delete the local file. Check permissions and try again.") }
    var deleteLocalFileMissing: String { pick("本地文件已不存在。", "The local file is already gone.") }

    func transferPeerLine(sending: Bool, peer: String, size: String) -> String {
        let direction = sending ? sentTo : receivedFrom
        return "\(direction) \(peer) · \(size)"
    }

    // MARK: - Settings

    var deviceNameSection: String { pick("本机名称", "Device name") }
    var deviceNameHint: String { pick("其他设备会看到这个名称。", "Other devices will see this name.") }
    var deviceNamePlaceholder: String { pick("设备名称", "Device name") }
    var save: String { pick("保存", "Save") }
    var appearanceSection: String { pick("外观", "Appearance") }
    var appearanceTitle: String { pick("界面外观", "Appearance") }
    var appearanceHint: String { pick("选择跟随系统，或固定使用浅色 / 深色模式。", "Follow the system, or keep Light or Dark mode.") }
    var languageSection: String { pick("语言", "Language") }
    var languageTitle: String { pick("界面语言", "Interface language") }
    var languageHint: String { pick("选择跟随系统，或固定使用中文 / English。", "Follow the system, or keep Chinese / English.") }
    var saveLocationSection: String { pick("文件保存位置", "Save location") }
    var currentPath: String { pick("当前路径", "Current path") }
    var chooseFolder: String { pick("选择文件夹…", "Choose folder…") }
    var openFolder: String { pick("打开文件夹", "Open folder") }
    var receiveSection: String { pick("接收偏好", "Receiving") }
    var autoReceive: String { pick("自动接收文件", "Auto-receive files") }
    var autoReceiveOnHint: String { pick("开启后自动接收来自已发现设备的文件。", "Files from discovered devices are received automatically.") }
    var autoReceiveOffHint: String { pick("关闭后每次接收都需要确认。", "Each incoming file requires confirmation.") }
    var localNetworkPermissionDenied: String { pick("未允许访问局域网", "Local network access denied") }
    var startupSection: String { pick("启动与菜单栏", "Startup and menu bar") }
    var launchAtLogin: String { pick("启动时打开", "Open at login") }
    var menuBarIcon: String { pick("菜单栏图标", "Menu bar icon") }
    var menuBarHint: String {
        pick(
            "开启菜单栏图标后，关闭主窗口时应用会继续在菜单栏运行。",
            "When the menu bar icon is on, Osbridge keeps running after the main window is closed."
        )
    }
    var aboutSection: String { pick("关于 Osbridge", "About Osbridge") }
    var version: String { pick("版本", "Version") }
    var protocolVersion: String { pick("协议版本", "Protocol") }
    var checkingUpdates: String { pick("正在检查…", "Checking…") }
    var checkForUpdates: String { pick("检查更新", "Check for Updates") }
    var download: String { pick("前往下载", "Download") }
    var aboutDisclaimer: String {
        pick(
            "Osbridge 在局域网内直接传输文件。本软件按现状提供，不附带任何明示或暗示担保。",
            "Osbridge transfers files directly on the local network. This software is provided as is, without warranty of any kind."
        )
    }
    var choosePanel: String { pick("选择", "Choose") }
    var addPanel: String { pick("添加", "Add") }

    // MARK: - Alerts / help / menus

    var notice: String { pick("提示", "Notice") }
    var ok: String { pick("好", "OK") }
    var cancel: String { pick("取消", "Cancel") }
    var deleteFile: String { pick("删除文件", "Delete file") }
    var deleteLocalFileMessage: String {
        pick("这会删除磁盘上的文件，记录仍可单独删除。", "This deletes the file from disk. The history record can still be deleted separately.")
    }
    var clearHistoryTitle: String { pick("清空传输记录", "Clear transfer history") }
    var clear: String { pick("清空", "Clear") }
    var clearHistoryMessage: String {
        pick("只会删除应用中的记录，不会删除本地文件。", "This only removes records from the app. Local files are kept.")
    }
    func incomingTitle(_ sender: String) -> String {
        pick("\(sender) 想发送文件", "\(sender) wants to send a file")
    }
    var file: String { pick("文件", "File") }
    var size: String { pick("大小", "Size") }
    var count: String { pick("数量", "Count") }
    var oneFile: String { pick("1 个文件", "1 file") }
    var saveTo: String { pick("保存位置", "Save to") }
    var decline: String { pick("拒绝", "Decline") }
    var keepBoth: String { pick("保留两个文件", "Keep both") }
    var overwrite: String { pick("覆盖", "Overwrite") }
    var accept: String { pick("接收", "Accept") }
    func receiveTimeoutHint(_ seconds: Int) -> String {
        pick("请在 \(seconds) 秒内确认，超时将自动拒绝。", "Confirm within \(seconds) seconds, or the transfer will be declined.")
    }
    var help: String { pick("使用说明", "Help") }
    var howToUse: String { pick("如何使用 Osbridge", "How to use Osbridge") }
    var helpStep1: String { pick("1. 两台电脑连接同一局域网，并打开 Osbridge。如果系统询问局域网权限，请选择允许；若之前拒绝了，可在概览或设置中重新申请。", "1. Connect both computers to the same local network and open Osbridge. Allow local network access if macOS asks. If you declined earlier, request it again from Overview or Settings.") }
    var helpStep2: String { pick("2. 在发送文件页选择对方设备。", "2. On the Send page, choose the other device.") }
    var helpStep3: String { pick("3. 拖入或选择文件后开始发送。也可以读取当前剪切板，发送给指定设备。", "3. Drag in or choose files, then start sending. You can also send the current clipboard to a device.") }
    var helpStep4: String { pick("4. 对方确认接收后，文件会保存到设定目录。", "4. After the other side accepts, the file is saved to the chosen folder.") }
    var helpStep5: String { pick("5. 打开聊天室后，可以群发文字和表情，也可以点选一台设备进行私聊。", "5. Open the chat room to broadcast text and emoji, or choose a device for a private chat.") }
    var close: String { pick("关闭", "Close") }
    var transferMenu: String { pick("传输", "Transfer") }
    var chooseFilesToSend: String { pick("选择文件发送…", "Choose files to send…") }
    var checkForUpdatesMenu: String { pick("检查更新…", "Check for Updates…") }
    var osbridgeHelp: String { pick("Osbridge 使用说明", "Osbridge Help") }
    var openOsbridge: String { pick("打开 Osbridge", "Open Osbridge") }
    var sendFilesMenu: String { pick("发送文件…", "Send files…") }
    var quitOsbridge: String { pick("退出 Osbridge", "Quit Osbridge") }
    var later: String { pick("稍后", "Later") }

    func wantsToSend(_ fileName: String) -> String {
        pick("想发送 \(fileName)", "Wants to send \(fileName)")
    }
    var sendCompletedTitle: String { pick("发送完成", "Sent") }
    func sentToDevice(file: String, device: String) -> String {
        pick("\(file) 已发送到 \(device)", "\(file) was sent to \(device)")
    }
    var sendFailedTitle: String { pick("发送失败", "Send failed") }
    var receiveCompletedTitle: String { pick("接收完成", "Received") }
    func receivedFromSender(file: String, sender: String) -> String {
        pick("来自 \(sender) 的 \(file) 已保存", "\(file) from \(sender) was saved")
    }
}

private struct AppLanguageKey: EnvironmentKey {
    static let defaultValue: ResolvedLanguage = LanguageStore.resolved
}

extension EnvironmentValues {
    var resolvedLanguage: ResolvedLanguage {
        get { self[AppLanguageKey.self] }
        set { self[AppLanguageKey.self] = newValue }
    }
}
