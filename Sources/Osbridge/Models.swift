import Foundation
import SwiftUI

enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum SidebarItem: String, CaseIterable, Identifiable, Hashable {
    case overview
    case send
    case history
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "概览"
        case .send: return "发送文件"
        case .history: return "传输记录"
        case .settings: return "设置"
        }
    }

    var symbol: String {
        switch self {
        case .overview: return "square.grid.2x2"
        case .send: return "paperplane"
        case .history: return "clock.arrow.circlepath"
        case .settings: return "gearshape"
        }
    }
}

enum DevicePlatform: String, Codable, Hashable {
    case darwin
    case windows
    case unknown

    var displayName: String {
        switch self {
        case .darwin: return "macOS"
        case .windows: return "Windows"
        case .unknown: return "未知系统"
        }
    }

    var symbol: String {
        switch self {
        case .darwin: return "laptopcomputer"
        case .windows: return "desktopcomputer"
        case .unknown: return "desktopcomputer"
        }
    }

    static func from(_ raw: String) -> DevicePlatform {
        switch raw.lowercased() {
        case "darwin", "macos", "mac": return .darwin
        case "windows", "win32", "win": return .windows
        default: return .unknown
        }
    }
}

struct PeerDevice: Identifiable, Hashable {
    var id: String
    var name: String
    var host: String
    var port: UInt16
    var platform: DevicePlatform
    var lastSeen: Date
    var isOnline: Bool
}

enum TransferDirection: String, Codable {
    case sending
    case receiving
}

enum TransferStatus: String, Codable {
    case queued
    case transferring
    case completed
    case failed

    var title: String {
        switch self {
        case .queued: return "等待发送"
        case .transferring: return "传输中"
        case .completed: return "已完成"
        case .failed: return "失败"
        }
    }
}

struct TransferRecord: Identifiable, Hashable, Codable {
    var id: UUID
    var peerName: String
    var peerId: String
    var direction: TransferDirection
    var fileName: String
    var fileCount: Int
    var totalBytes: Int64
    var transferredBytes: Int64
    var status: TransferStatus
    var startedAt: Date
    var finishedAt: Date?
    var errorMessage: String?
    var savedPath: String?
    var sourcePaths: [String]
    var bytesPerSecond: Double = 0

    enum CodingKeys: String, CodingKey {
        case id, peerName, peerId, direction, fileName, fileCount, totalBytes, transferredBytes
        case status, startedAt, finishedAt, errorMessage, savedPath, sourcePaths, bytesPerSecond
    }

    init(
        id: UUID,
        peerName: String,
        peerId: String,
        direction: TransferDirection,
        fileName: String,
        fileCount: Int,
        totalBytes: Int64,
        transferredBytes: Int64,
        status: TransferStatus,
        startedAt: Date,
        finishedAt: Date?,
        errorMessage: String?,
        savedPath: String?,
        sourcePaths: [String],
        bytesPerSecond: Double = 0
    ) {
        self.id = id
        self.peerName = peerName
        self.peerId = peerId
        self.direction = direction
        self.fileName = fileName
        self.fileCount = fileCount
        self.totalBytes = totalBytes
        self.transferredBytes = transferredBytes
        self.status = status
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.errorMessage = errorMessage
        self.savedPath = savedPath
        self.sourcePaths = sourcePaths
        self.bytesPerSecond = bytesPerSecond
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        peerName = try container.decode(String.self, forKey: .peerName)
        peerId = try container.decode(String.self, forKey: .peerId)
        direction = try container.decode(TransferDirection.self, forKey: .direction)
        fileName = try container.decode(String.self, forKey: .fileName)
        fileCount = try container.decode(Int.self, forKey: .fileCount)
        totalBytes = try container.decode(Int64.self, forKey: .totalBytes)
        transferredBytes = try container.decode(Int64.self, forKey: .transferredBytes)
        status = try container.decode(TransferStatus.self, forKey: .status)
        startedAt = try container.decode(Date.self, forKey: .startedAt)
        finishedAt = try container.decodeIfPresent(Date.self, forKey: .finishedAt)
        errorMessage = try container.decodeIfPresent(String.self, forKey: .errorMessage)
        savedPath = try container.decodeIfPresent(String.self, forKey: .savedPath)
        sourcePaths = try container.decodeIfPresent([String].self, forKey: .sourcePaths) ?? []
        bytesPerSecond = try container.decodeIfPresent(Double.self, forKey: .bytesPerSecond) ?? 0
    }

    var progress: Double {
        guard totalBytes > 0 else { return status == .completed ? 1 : 0 }
        return min(1, Double(transferredBytes) / Double(totalBytes))
    }

    var remainingText: String {
        guard status == .transferring, bytesPerSecond > 1 else { return "" }
        let remain = Double(max(0, totalBytes - transferredBytes)) / bytesPerSecond
        if remain < 60 { return "剩余 \(Int(remain)) 秒" }
        return "剩余 \(Int(remain / 60)) 分钟"
    }

    var speedText: String {
        guard status == .transferring, bytesPerSecond > 1 else { return "" }
        return "\(FileOps.formatBytes(Int64(bytesPerSecond)))/s"
    }
}

enum ReceiveDecision {
    case reject
    case accept(overwrite: Bool)
}

struct IncomingReceiveRequest: Identifiable {
    var id: UUID
    var senderName: String
    var senderId: String
    var fileName: String
    var size: Int64
    var saveDirectory: URL
    var hasConflict: Bool
}

enum SendPhase {
    case idle
    case sending
    case completed
}

enum NetworkStatus: String {
    case connected = "局域网已连接"
    case scanning = "正在扫描设备"
    case offline = "未连接网络"
    case discoveryFailed = "发现服务未启动"
}

enum OsbridgeError: LocalizedError {
    case pathInvalid(String)
    case io(String)
    case network(String)
    case http(Int, String)
    case noDevice
    case noFiles

    var errorDescription: String? {
        switch self {
        case .pathInvalid:
            return "文件名不合法，已拒绝保存。"
        case .io(let message):
            return message
        case .network(let message):
            return message
        case .http(_, let message):
            return message
        case .noDevice:
            return "请先选择一台附近设备。"
        case .noFiles:
            return "请先添加要发送的文件。"
        }
    }
}

enum CopyText {
    static let noNetwork = "当前没有可用的网络连接，请连接 Wi-Fi 或以太网。"
    static let noDevices = "暂未发现其他设备，请确认两台电脑连接同一个网络。"
    static let deviceOffline = "目标设备已离线，请重新选择设备。"
    static let firewall = "Osbridge 无法通过局域网通信，请在系统设置中允许网络访问。"
    static let fileMissing = "文件已被移动或删除，请重新选择。"
    static let nameConflict = "目标文件夹中已有同名文件，请选择覆盖或保留两个文件。"
    static let sendFailed = "传输中断，请检查网络后重试。"
    static let diskFull = "目标设备没有足够的存储空间。"
    static let noPermission = "Osbridge 没有访问该文件夹的权限，请在系统设置中授权。"
    static let discoveryFailed = "发现服务未启动"
    static let inboxFailed = "Osbridge 无法通过局域网通信，请在系统设置中允许网络访问。"
    static let connectFailed = "传输中断，请检查网络后重试。"
    static let receiveFailed = "接收文件失败。"
    static let waitingDevices = "正在等待附近设备上线"
}
