import Foundation
import SwiftUI

enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return L10n.current.followSystem
        case .light: return L10n.current.light
        case .dark: return L10n.current.dark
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
    case chat
    case history
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return L10n.current.overview
        case .send: return L10n.current.sendFiles
        case .chat: return L10n.current.chatRoom
        case .history: return L10n.current.history
        case .settings: return L10n.current.settings
        }
    }

    var symbol: String {
        switch self {
        case .overview: return "square.grid.2x2"
        case .send: return "paperplane"
        case .chat: return "bubble.left.and.bubble.right"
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
        case .unknown: return L10n.current.unknownPlatform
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
    case cancelled

    var title: String {
        switch self {
        case .queued: return L10n.current.queued
        case .transferring: return L10n.current.transferring
        case .completed: return L10n.current.completed
        case .failed: return L10n.current.failed
        case .cancelled: return L10n.current.cancelled
        }
    }

    var isFinished: Bool {
        self == .completed || self == .failed || self == .cancelled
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
    var localFileDeleted: Bool = false

    enum CodingKeys: String, CodingKey {
        case id, peerName, peerId, direction, fileName, fileCount, totalBytes, transferredBytes
        case status, startedAt, finishedAt, errorMessage, savedPath, sourcePaths, bytesPerSecond
        case localFileDeleted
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
        bytesPerSecond: Double = 0,
        localFileDeleted: Bool = false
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
        self.localFileDeleted = localFileDeleted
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
        localFileDeleted = try container.decodeIfPresent(Bool.self, forKey: .localFileDeleted) ?? false
    }

    var progress: Double {
        guard totalBytes > 0 else { return status == .completed ? 1 : 0 }
        return min(1, Double(transferredBytes) / Double(totalBytes))
    }

    var isWaitingForAccept: Bool {
        status == .transferring && direction == .sending && totalBytes > 0 && transferredBytes >= totalBytes
    }

    var statusTitle: String {
        isWaitingForAccept ? L10n.current.waitingForAccept : status.title
    }

    var remainingText: String {
        guard status == .transferring, !isWaitingForAccept, bytesPerSecond > 1 else { return "" }
        let remain = Double(max(0, totalBytes - transferredBytes)) / bytesPerSecond
        if remain < 60 { return L10n.current.remainingSeconds(Int(remain)) }
        return L10n.current.remainingMinutes(Int(remain / 60))
    }

    var speedText: String {
        guard status == .transferring, !isWaitingForAccept, bytesPerSecond > 1 else { return "" }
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
    var expiresAt: Date
}

enum SendPhase {
    case idle
    case sending
    case completed
}

struct SendCompletionSummary: Equatable {
    var deviceName: String
    var fileCount: Int
    var totalBytes: Int64
}

enum ChatSendStatus: String, Codable, Hashable {
    case sending
    case sent
    case failed
}

enum ChatConversation {
    static let broadcastId = "broadcast"
}

struct ChatMessage: Identifiable, Hashable, Codable {
    var id: String
    var senderId: String
    var senderName: String
    var text: String
    var sentAt: Date
    var isLocal: Bool
    var status: ChatSendStatus
    var recipientId: String? = nil
    var recipientName: String? = nil

    var isDirect: Bool {
        !(recipientId ?? "").isEmpty
    }

    var conversationId: String {
        guard isDirect else { return ChatConversation.broadcastId }
        return isLocal ? (recipientId ?? ChatConversation.broadcastId) : senderId
    }

    enum CodingKeys: String, CodingKey {
        case id, senderId, senderName, text, sentAt, isLocal, status, recipientId, recipientName
    }

    init(
        id: String,
        senderId: String,
        senderName: String,
        text: String,
        sentAt: Date,
        isLocal: Bool,
        status: ChatSendStatus,
        recipientId: String? = nil,
        recipientName: String? = nil
    ) {
        self.id = id
        self.senderId = senderId
        self.senderName = senderName
        self.text = text
        self.sentAt = sentAt
        self.isLocal = isLocal
        self.status = status
        self.recipientId = recipientId
        self.recipientName = recipientName
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        senderId = try container.decode(String.self, forKey: .senderId)
        senderName = try container.decode(String.self, forKey: .senderName)
        text = try container.decode(String.self, forKey: .text)
        sentAt = try container.decode(Date.self, forKey: .sentAt)
        isLocal = try container.decode(Bool.self, forKey: .isLocal)
        status = try container.decode(ChatSendStatus.self, forKey: .status)
        recipientId = try container.decodeIfPresent(String.self, forKey: .recipientId)
        recipientName = try container.decodeIfPresent(String.self, forKey: .recipientName)
    }
}

enum NetworkStatus {
    case connected
    case scanning
    case offline
    case discoveryFailed
    case permissionDenied

    var title: String {
        switch self {
        case .connected: return L10n.current.networkConnected
        case .scanning: return L10n.current.networkScanning
        case .offline: return L10n.current.networkOffline
        case .discoveryFailed: return L10n.current.networkDiscoveryFailed
        case .permissionDenied: return L10n.current.networkPermissionDenied
        }
    }
}

enum OsbridgeError: LocalizedError {
    case pathInvalid(String)
    case io(String)
    case network(String)
    case http(Int, String)
    case noDevice
    case noFiles
    case emptyClipboard
    case unsupportedClipboard
    case emptyChat
    case chatTooLong
    case chatUnsupported
    case cancelled
    case acceptTimedOut
    case fileTooLarge

    var errorDescription: String? {
        switch self {
        case .pathInvalid:
            return L10n.current.invalidFileName
        case .io(let message):
            return message
        case .network(let message):
            return message
        case .http(_, let message):
            return message
        case .noDevice:
            return L10n.current.noDevice
        case .noFiles:
            return L10n.current.noFiles
        case .emptyClipboard:
            return L10n.current.emptyClipboard
        case .unsupportedClipboard:
            return L10n.current.unsupportedClipboard
        case .emptyChat:
            return L10n.current.emptyChat
        case .chatTooLong:
            return L10n.current.chatTooLong
        case .chatUnsupported:
            return L10n.current.chatUnsupported
        case .cancelled:
            return L10n.current.sendCancelled
        case .acceptTimedOut:
            return L10n.current.acceptTimedOut
        case .fileTooLarge:
            return L10n.current.fileTooLarge(OsbridgeProtocol.maxFileSizeText)
        }
    }
}

enum CopyText {
    static var noNetwork: String { L10n.current.noNetwork }
    static var noDevices: String { L10n.current.noDevices }
    static var deviceOffline: String { L10n.current.deviceOffline }
    static var firewall: String { L10n.current.firewall }
    static var fileMissing: String { L10n.current.fileMissing }
    static var nameConflict: String { L10n.current.nameConflict }
    static var sendFailed: String { L10n.current.sendFailed }
    static var diskFull: String { L10n.current.diskFull }
    static var noPermission: String { L10n.current.noPermission }
    static var discoveryFailed: String { L10n.current.discoveryFailed }
    static var inboxFailed: String { L10n.current.firewall }
    static var connectFailed: String { L10n.current.sendFailed }
    static var receiveFailed: String { L10n.current.receiveFailed }
    static var waitingDevices: String { L10n.current.waitingDevices }
    static var updateCheckFailed: String { L10n.current.updateCheckFailed }
    static var updateAvailableTitle: String { L10n.current.updateAvailableTitle }
    static var updateUpToDate: String { L10n.current.updateUpToDate }
    static var updateChecking: String { L10n.current.updateChecking }
}
