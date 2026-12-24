import Darwin
import Foundation

enum OsbridgeProtocol {
    static let name = "osbridge-lan-v1"
    static let discoveryPort: UInt16 = 48922
    static let transferPort: UInt16 = 48921
    static let helloInterval: TimeInterval = 3
    static let offlineAfter: TimeInterval = 12
    static let removeOfflineAfter: TimeInterval = 24
    static let receivePath = "/api/inbox"
    static let chatPath = "/api/chat"
    static let helloType = "osbridge:hello"
    static let chatType = "osbridge:chat"
    static let maxChatCharacters = 4000
    static let maxChatBodyBytes = 16 * 1024
    static let maxFileBytes: Int64 = 8 * 1024 * 1024 * 1024
    static let archiveRecommendFileCount = 20
    static let acceptTimeout: TimeInterval = 60
    static let acceptResponseTimeout: TimeInterval = 65
    static let platform = "darwin"
    static let appVersion = "1.7.1"

    static func isFileSizeAllowed(_ size: Int64) -> Bool {
        size >= 0 && size <= maxFileBytes
    }

    static var maxFileSizeText: String { "8 GB" }
}

struct HelloPacket: Codable, Equatable {
    var type: String
    var id: String
    var name: String
    var host: String
    var port: UInt16
    var platform: String
    var at: Int64

    static func parse(_ data: Data) -> HelloPacket? {
        var payload = data
        if payload.starts(with: [0xEF, 0xBB, 0xBF]) {
            payload.removeFirst(3)
        }
        if let packet = try? JSONDecoder().decode(HelloPacket.self, from: payload) {
            return packet.normalized()
        }
        guard
            let object = try? JSONSerialization.jsonObject(with: payload),
            let dict = object as? [String: Any]
        else {
            return nil
        }

        let type = stringValue(dict, keys: ["type", "Type"]) ?? OsbridgeProtocol.helloType
        let id = stringValue(dict, keys: ["id", "Id", "deviceId", "DeviceId"]) ?? ""
        let name = stringValue(dict, keys: ["name", "Name", "deviceName", "DeviceName"]) ?? ""
        let host = stringValue(dict, keys: ["host", "Host", "ip", "IP", "address", "Address"]) ?? ""
        let platform = stringValue(dict, keys: ["platform", "Platform", "os", "OS"]) ?? "unknown"
        let port = uint16Value(dict, keys: ["port", "Port"]) ?? OsbridgeProtocol.transferPort
        let at = int64Value(dict, keys: ["at", "At", "timestamp", "Timestamp"]) ?? Int64(Date().timeIntervalSince1970 * 1000)

        guard !id.isEmpty, !name.isEmpty else { return nil }
        return HelloPacket(
            type: type,
            id: id,
            name: name,
            host: host,
            port: port,
            platform: platform,
            at: at
        ).normalized()
    }

    func normalized() -> HelloPacket? {
        let trimmedType = type.trimmingCharacters(in: .whitespacesAndNewlines)
        let acceptedTypes = [OsbridgeProtocol.helloType, "hello", "osbridge-hello"]
        if !trimmedType.isEmpty, !acceptedTypes.contains(trimmedType) {
            return nil
        }
        guard !id.isEmpty, !name.isEmpty else { return nil }
        var copy = self
        copy.type = OsbridgeProtocol.helloType
        copy.port = port == 0 ? OsbridgeProtocol.transferPort : port
        return copy
    }

    private static func value(_ dict: [String: Any], keys: [String]) -> Any? {
        for key in keys {
            if let value = dict[key] { return value }
        }
        let lowered = Dictionary(uniqueKeysWithValues: dict.map { ($0.key.lowercased(), $0.value) })
        for key in keys {
            if let value = lowered[key.lowercased()] { return value }
        }
        return nil
    }

    private static func stringValue(_ dict: [String: Any], keys: [String]) -> String? {
        guard let raw = value(dict, keys: keys) else { return nil }
        if let text = raw as? String {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        if let number = raw as? NSNumber {
            return number.stringValue
        }
        return nil
    }

    private static func uint16Value(_ dict: [String: Any], keys: [String]) -> UInt16? {
        guard let raw = value(dict, keys: keys) else { return nil }
        if let number = raw as? NSNumber { return number.uint16Value }
        if let text = raw as? String { return UInt16(text.trimmingCharacters(in: .whitespacesAndNewlines)) }
        return nil
    }

    private static func int64Value(_ dict: [String: Any], keys: [String]) -> Int64? {
        guard let raw = value(dict, keys: keys) else { return nil }
        if let number = raw as? NSNumber { return number.int64Value }
        if let text = raw as? String { return Int64(text.trimmingCharacters(in: .whitespacesAndNewlines)) }
        return nil
    }
}

struct InboxSuccess: Codable {
    var ok: Bool
    var name: String
    var size: Int64
}

struct ChatPacket: Codable, Equatable {
    var type: String
    var id: String
    var senderId: String
    var senderName: String
    var text: String
    var at: Int64
    var recipientId: String? = nil

    var isDirect: Bool {
        !(recipientId ?? "").isEmpty
    }

    static func parse(_ data: Data) -> ChatPacket? {
        if let packet = try? JSONDecoder().decode(ChatPacket.self, from: data) {
            return packet.normalized()
        }
        guard
            let object = try? JSONSerialization.jsonObject(with: data),
            let dict = object as? [String: Any]
        else {
            return nil
        }
        let type = stringValue(dict, keys: ["type", "Type"]) ?? OsbridgeProtocol.chatType
        let id = stringValue(dict, keys: ["id", "Id", "messageId", "MessageId"]) ?? ""
        let senderId = stringValue(dict, keys: ["senderId", "SenderId", "sender_id"]) ?? ""
        let senderName = stringValue(dict, keys: ["senderName", "SenderName", "sender", "Sender"]) ?? ""
        let text = stringValue(dict, keys: ["text", "Text", "message", "Message"]) ?? ""
        let at = int64Value(dict, keys: ["at", "At", "timestamp", "Timestamp"]) ?? Int64(Date().timeIntervalSince1970 * 1000)
        let recipientId = stringValue(dict, keys: ["recipientId", "RecipientId", "recipient_id", "toId", "ToId"])
        return ChatPacket(
            type: type,
            id: id,
            senderId: senderId,
            senderName: senderName,
            text: text,
            at: at,
            recipientId: recipientId
        ).normalized()
    }

    func normalized() -> ChatPacket? {
        let trimmedType = type.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedType.isEmpty, trimmedType != OsbridgeProtocol.chatType, trimmedType != "chat" {
            return nil
        }
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedId = id.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSenderId = senderId.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSenderName = senderName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedId.isEmpty, !trimmedSenderId.isEmpty, !trimmedSenderName.isEmpty, !trimmedText.isEmpty else { return nil }
        guard trimmedText.count <= OsbridgeProtocol.maxChatCharacters else { return nil }
        var copy = self
        copy.type = OsbridgeProtocol.chatType
        copy.id = trimmedId
        copy.senderId = trimmedSenderId
        copy.senderName = trimmedSenderName
        copy.text = trimmedText
        let trimmedRecipient = recipientId?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        copy.recipientId = trimmedRecipient.isEmpty ? nil : trimmedRecipient
        return copy
    }

    private static func value(_ dict: [String: Any], keys: [String]) -> Any? {
        for key in keys {
            if let value = dict[key] { return value }
        }
        let lowered = Dictionary(uniqueKeysWithValues: dict.map { ($0.key.lowercased(), $0.value) })
        for key in keys {
            if let value = lowered[key.lowercased()] { return value }
        }
        return nil
    }

    private static func stringValue(_ dict: [String: Any], keys: [String]) -> String? {
        guard let raw = value(dict, keys: keys) else { return nil }
        if let text = raw as? String {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        if let number = raw as? NSNumber {
            return number.stringValue
        }
        return nil
    }

    private static func int64Value(_ dict: [String: Any], keys: [String]) -> Int64? {
        guard let raw = value(dict, keys: keys) else { return nil }
        if let number = raw as? NSNumber { return number.int64Value }
        if let text = raw as? String { return Int64(text.trimmingCharacters(in: .whitespacesAndNewlines)) }
        return nil
    }
}

struct ChatSuccess: Codable {
    var ok: Bool
    var id: String
}

enum FilenameCodec {
    static func encode(_ name: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return name.addingPercentEncoding(withAllowedCharacters: allowed) ?? name
    }

    static func decode(_ raw: String) -> String {
        raw.removingPercentEncoding ?? raw
    }

    static func sanitize(_ raw: String) throws -> String {
        let decoded = decode(raw).replacingOccurrences(of: "\\", with: "/")
        let trimmed = decoded.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.split(separator: "/").last.map(String.init) ?? ""
        if name.isEmpty || name == "." || name == ".." || name.contains(":") || name.contains("\0") {
            throw OsbridgeError.pathInvalid(raw)
        }
        return name
    }
}

enum LANGuard {
    static func isAllowed(_ raw: String) -> Bool {
        var host = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let start = host.firstIndex(of: "("), let end = host.lastIndex(of: ")"), start < end {
            host = String(host[host.index(after: start)..<end])
        }
        if host.hasPrefix("::ffff:") {
            host = String(host.dropFirst(7))
        }
        if host == "127.0.0.1" || host == "::1" || host == "localhost" { return true }
        if host.hasPrefix("10.") || host.hasPrefix("192.168.") || host.hasPrefix("169.254.") { return true }
        if host.hasPrefix("172.") {
            let parts = host.split(separator: ".")
            if parts.count > 1, let second = Int(parts[1]), (16...31).contains(second) {
                return true
            }
        }
        let lower = host.lowercased()
        if lower.hasPrefix("fe80:") || lower.hasPrefix("fc") || lower.hasPrefix("fd") {
            return true
        }
        return false
    }
}

enum LocalNetwork {
    static func primaryIPv4() -> String {
        let addresses = ipv4Addresses()
        if let lan = addresses.first(where: { LANGuard.isAllowed($0) && $0 != "127.0.0.1" && !$0.hasPrefix("127.") }) {
            return lan
        }
        return addresses.first ?? "127.0.0.1"
    }

    static func ipv4Addresses() -> [String] {
        var addresses: [String] = []
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return addresses }
        defer { freeifaddrs(ifaddr) }

        var pointer: UnsafeMutablePointer<ifaddrs>? = first
        while let current = pointer {
            defer { pointer = current.pointee.ifa_next }
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0
            guard isUp, !isLoopback, let addr = current.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) else {
                continue
            }
            var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            getnameinfo(
                addr,
                socklen_t(addr.pointee.sa_len),
                &hostname,
                socklen_t(hostname.count),
                nil,
                0,
                NI_NUMERICHOST
            )
            let address = String(cString: hostname)
            let ifName = String(cString: current.pointee.ifa_name)
            guard isUsableLANAddress(interfaceName: ifName, address: address) else { continue }
            addresses.append(address)
        }
        return addresses
    }

    static func isUsableLANAddress(interfaceName: String, address: String) -> Bool {
        if interfaceName.hasPrefix("utun") || interfaceName.hasPrefix("awdl") || interfaceName.hasPrefix("llw") {
            return false
        }
        if address.hasPrefix("169.254.") || address.hasPrefix("198.18.") || address.hasPrefix("198.19.") {
            return false
        }
        return !address.isEmpty
    }

    static func broadcastAddresses() -> [String] {
        var addresses: [String] = ["255.255.255.255"]
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return addresses }
        defer { freeifaddrs(ifaddr) }

        var pointer: UnsafeMutablePointer<ifaddrs>? = first
        while let current = pointer {
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0
            let isBroadcast = (flags & IFF_BROADCAST) != 0
            if isUp, !isLoopback, isBroadcast,
               let broadcast = current.pointee.ifa_dstaddr,
               broadcast.pointee.sa_family == UInt8(AF_INET) {
                var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                getnameinfo(
                    broadcast,
                    socklen_t(broadcast.pointee.sa_len),
                    &hostname,
                    socklen_t(hostname.count),
                    nil,
                    0,
                    NI_NUMERICHOST
                )
                let address = String(cString: hostname)
                if !address.isEmpty, !addresses.contains(address) {
                    addresses.append(address)
                }
            }
            pointer = current.pointee.ifa_next
        }
        return addresses
    }
}
