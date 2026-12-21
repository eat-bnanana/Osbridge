import AppKit
import Darwin
import Foundation
import Network

enum LocalNetworkPermissionStatus: Equatable {
    case notRequired
    case unknown
    case granted
    case denied
    case requesting

    var allowsDiscovery: Bool {
        self == .notRequired || self == .granted || self == .unknown || self == .requesting
    }
}

enum LocalNetworkPermissionService {
    static var isRequired: Bool {
        ProcessInfo.processInfo.isOperatingSystemAtLeast(
            OperatingSystemVersion(majorVersion: 15, minorVersion: 0, patchVersion: 0)
        )
    }

    /// Triggers the system local-network alert when the privilege is still undetermined.
    /// After the user has already denied access, macOS will not show the alert again.
    static func triggerAlert() {
        guard isRequired else { return }
        connectLinkLocalIPv6Sockets()
        connectIPv4BroadcastSocket()
        sendBroadcastProbe()
    }

    static func probe() async -> LocalNetworkPermissionStatus {
        guard isRequired else { return .notRequired }

        switch await probeWithNWConnection() {
        case .granted:
            return .granted
        case .denied:
            return .denied
        case .notRequired, .unknown, .requesting:
            break
        }

        if canSendBroadcast() {
            return .granted
        }
        return .denied
    }

    static func openSystemSettings() {
        let candidates = [
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?privacy-localnetwork",
            "x-apple.systempreferences:com.apple.preference.security?Privacy_LocalNetwork",
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension"
        ]
        for candidate in candidates {
            guard let url = URL(string: candidate) else { continue }
            if NSWorkspace.shared.open(url) {
                return
            }
        }
    }

    private static func probeWithNWConnection() async -> LocalNetworkPermissionStatus {
        let hostName = LocalNetwork.broadcastAddresses().first { $0 != "255.255.255.255" }
            ?? LocalNetwork.ipv4Addresses().first
            ?? "224.0.0.251"
        return await withCheckedContinuation { continuation in
            let connection = NWConnection(
                host: NWEndpoint.Host(hostName),
                port: 9,
                using: .udp
            )
            let finisher = ProbeFinisher(continuation: continuation, connection: connection)
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    finisher.finish(.granted)
                case .waiting:
                    if case .localNetworkDenied? = connection.currentPath?.unsatisfiedReason {
                        finisher.finish(.denied)
                    }
                case .failed:
                    if case .localNetworkDenied? = connection.currentPath?.unsatisfiedReason {
                        finisher.finish(.denied)
                    } else {
                        finisher.finish(.unknown)
                    }
                default:
                    break
                }
            }
            connection.start(queue: DispatchQueue.global(qos: .userInitiated))
            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 1.2) {
                if case .localNetworkDenied? = connection.currentPath?.unsatisfiedReason {
                    finisher.finish(.denied)
                } else if connection.state == .ready {
                    finisher.finish(.granted)
                } else {
                    finisher.finish(.unknown)
                }
            }
        }
    }

    private static func canSendBroadcast() -> Bool {
        let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
        guard fd >= 0 else { return false }
        defer { close(fd) }

        var yes: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_BROADCAST, &yes, socklen_t(MemoryLayout<Int32>.size))

        var succeeded = false
        let payload: [UInt8] = [0]
        for host in LocalNetwork.broadcastAddresses() {
            var addr = sockaddr_in()
            addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            addr.sin_family = sa_family_t(AF_INET)
            addr.sin_port = UInt16(9).bigEndian
            addr.sin_addr = in_addr(s_addr: inet_addr(host))

            let sent = payload.withUnsafeBytes { buffer in
                withUnsafePointer(to: &addr) {
                    $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                        sendto(fd, buffer.baseAddress, payload.count, 0, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                    }
                }
            }
            if sent >= 0 {
                succeeded = true
            }
        }
        return succeeded
    }

    private static func connectIPv4BroadcastSocket() {
        let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
        guard fd >= 0 else { return }
        defer { close(fd) }

        var yes: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_BROADCAST, &yes, socklen_t(MemoryLayout<Int32>.size))

        for host in LocalNetwork.broadcastAddresses() {
            var addr = sockaddr_in()
            addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            addr.sin_family = sa_family_t(AF_INET)
            addr.sin_port = UInt16(9).bigEndian
            addr.sin_addr = in_addr(s_addr: inet_addr(host))
            _ = withUnsafePointer(to: &addr) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
        }
    }

    private static func sendBroadcastProbe() {
        _ = canSendBroadcast()
    }

    /// Apple TN3179: connecting a UDP socket to a local network address triggers
    /// the local network alert without generating traffic.
    private static func connectLinkLocalIPv6Sockets() {
        let addresses = selectedLinkLocalIPv6Addresses()
        for address in addresses {
            let sock6 = socket(AF_INET6, SOCK_DGRAM, 0)
            guard sock6 >= 0 else { return }
            defer { close(sock6) }

            withUnsafePointer(to: address) { sa6 in
                sa6.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                    _ = connect(sock6, sa, socklen_t(sa.pointee.sa_len))
                }
            }
        }
    }

    private static func selectedLinkLocalIPv6Addresses() -> [sockaddr_in6] {
        let r1 = (0..<8).map { _ in UInt8.random(in: 0...255) }
        let r2 = (0..<8).map { _ in UInt8.random(in: 0...255) }
        return Array(
            ipv6AddressesOfBroadcastCapableInterfaces()
                .filter { isIPv6AddressLinkLocal($0) }
                .map { address -> sockaddr_in6 in
                    var addr = address
                    addr.sin6_port = UInt16(9).bigEndian
                    return addr
                }
                .map {
                    [
                        setIPv6LinkLocalAddressHostPart(of: $0, to: r1),
                        setIPv6LinkLocalAddressHostPart(of: $0, to: r2)
                    ]
                }
                .joined()
        )
    }

    private static func setIPv6LinkLocalAddressHostPart(of address: sockaddr_in6, to hostPart: [UInt8]) -> sockaddr_in6 {
        precondition(hostPart.count == 8)
        var result = address
        withUnsafeMutableBytes(of: &result.sin6_addr) { buffer in
            buffer[8...].copyBytes(from: hostPart)
        }
        return result
    }

    private static func isIPv6AddressLinkLocal(_ address: sockaddr_in6) -> Bool {
        address.sin6_addr.__u6_addr.__u6_addr8.0 == 0xfe
            && (address.sin6_addr.__u6_addr.__u6_addr8.1 & 0xc0) == 0x80
    }

    private static func ipv6AddressesOfBroadcastCapableInterfaces() -> [sockaddr_in6] {
        var addrList: UnsafeMutablePointer<ifaddrs>?
        let err = getifaddrs(&addrList)
        guard err == 0, let start = addrList else { return [] }
        defer { freeifaddrs(start) }
        return sequence(first: start, next: { $0.pointee.ifa_next })
            .compactMap { item -> sockaddr_in6? in
                guard
                    (item.pointee.ifa_flags & UInt32(bitPattern: IFF_BROADCAST)) != 0,
                    let sa = item.pointee.ifa_addr,
                    sa.pointee.sa_family == AF_INET6,
                    sa.pointee.sa_len >= MemoryLayout<sockaddr_in6>.size
                else { return nil }
                return UnsafeRawPointer(sa).load(as: sockaddr_in6.self)
            }
    }
}

private final class ProbeFinisher: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<LocalNetworkPermissionStatus, Never>?
    private let connection: NWConnection

    init(continuation: CheckedContinuation<LocalNetworkPermissionStatus, Never>, connection: NWConnection) {
        self.continuation = continuation
        self.connection = connection
    }

    func finish(_ status: LocalNetworkPermissionStatus) {
        lock.lock()
        let pending = continuation
        continuation = nil
        lock.unlock()
        guard let pending else { return }
        connection.cancel()
        pending.resume(returning: status)
    }
}
