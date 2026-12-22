import Darwin
import Foundation

final class DiscoveryService: @unchecked Sendable {
    var onDevicesChanged: (([PeerDevice]) -> Void)?
    var onFailed: ((String) -> Void)?

    private let queue = DispatchQueue(label: "osbridge.discovery")
    private var socketFD: Int32 = -1
    private var receiveSource: DispatchSourceRead?
    private var helloTimer: DispatchSourceTimer?
    private var pruneTimer: DispatchSourceTimer?
    private var devices: [String: PeerDevice] = [:]
    private var deviceId = ""
    private var deviceName = ""
    private var transferPort: UInt16 = OsbridgeProtocol.transferPort

    func start(deviceId: String, deviceName: String, transferPort: UInt16 = OsbridgeProtocol.transferPort) {
        queue.async {
            self.deviceId = deviceId
            self.deviceName = deviceName
            self.transferPort = transferPort
            self.openSocket()
            self.startTimers()
            self.broadcastHello()
        }
    }

    func update(deviceName: String) {
        queue.async {
            self.deviceName = deviceName
            self.broadcastHello()
        }
    }

    func stop() {
        queue.async {
            self.helloTimer?.cancel()
            self.pruneTimer?.cancel()
            self.helloTimer = nil
            self.pruneTimer = nil
            self.receiveSource?.cancel()
            self.receiveSource = nil
            if self.socketFD >= 0 {
                close(self.socketFD)
                self.socketFD = -1
            }
            self.devices.removeAll()
        }
    }

    private func openSocket() {
        if socketFD >= 0 { return }
        let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
        guard fd >= 0 else {
            onFailed?(CopyText.discoveryFailed)
            return
        }

        var yes: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
        setsockopt(fd, SOL_SOCKET, SO_REUSEPORT, &yes, socklen_t(MemoryLayout<Int32>.size))
        setsockopt(fd, SOL_SOCKET, SO_BROADCAST, &yes, socklen_t(MemoryLayout<Int32>.size))
        _ = fcntl(fd, F_SETFL, O_NONBLOCK)

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = OsbridgeProtocol.discoveryPort.bigEndian
        addr.sin_addr = in_addr(s_addr: INADDR_ANY)

        let bindResult = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bindResult == 0 else {
            close(fd)
            onFailed?(CopyText.discoveryFailed)
            return
        }

        socketFD = fd
        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        source.setEventHandler { [weak self] in
            self?.receiveAvailable()
        }
        source.setCancelHandler { [weak self] in
            if let current = self?.socketFD, current == fd {
                close(fd)
                self?.socketFD = -1
            }
        }
        source.resume()
        receiveSource = source
    }

    private func startTimers() {
        helloTimer?.cancel()
        pruneTimer?.cancel()

        let hello = DispatchSource.makeTimerSource(queue: queue)
        hello.schedule(deadline: .now() + OsbridgeProtocol.helloInterval, repeating: OsbridgeProtocol.helloInterval)
        hello.setEventHandler { [weak self] in
            self?.broadcastHello()
        }
        hello.resume()
        helloTimer = hello

        let prune = DispatchSource.makeTimerSource(queue: queue)
        prune.schedule(deadline: .now() + 1, repeating: 1)
        prune.setEventHandler { [weak self] in
            self?.pruneDevices()
        }
        prune.resume()
        pruneTimer = prune
    }

    private func broadcastHello() {
        guard socketFD >= 0 else { return }
        let packet = HelloPacket(
            type: OsbridgeProtocol.helloType,
            id: deviceId,
            name: deviceName,
            host: LocalNetwork.primaryIPv4(),
            port: transferPort,
            platform: OsbridgeProtocol.platform,
            at: Int64(Date().timeIntervalSince1970 * 1000)
        )
        guard let data = try? JSONEncoder().encode(packet) else { return }

        for host in LocalNetwork.broadcastAddresses() {
            var addr = sockaddr_in()
            addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            addr.sin_family = sa_family_t(AF_INET)
            addr.sin_port = OsbridgeProtocol.discoveryPort.bigEndian
            addr.sin_addr = in_addr(s_addr: inet_addr(host))

            data.withUnsafeBytes { buffer in
                _ = withUnsafePointer(to: &addr) {
                    $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                        sendto(socketFD, buffer.baseAddress, data.count, 0, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                    }
                }
            }
        }
    }

    private func receiveAvailable() {
        while true {
            var buffer = [UInt8](repeating: 0, count: 4096)
            var addr = sockaddr_in()
            var addrLen = socklen_t(MemoryLayout<sockaddr_in>.size)
            let count = withUnsafeMutablePointer(to: &addr) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    recvfrom(socketFD, &buffer, buffer.count, 0, $0, &addrLen)
                }
            }
            if count <= 0 { break }

            let data = Data(buffer.prefix(count))
            guard let packet = HelloPacket.parse(data) else { continue }
            guard packet.id != deviceId else { continue }

            let sourceHost = String(cString: inet_ntoa(addr.sin_addr))
            var host = packet.host
            if LANGuard.isAllowed(sourceHost), !sourceHost.hasPrefix("127.") {
                host = sourceHost
            } else if host.isEmpty || host == "0.0.0.0" || host.hasPrefix("127.") || !LANGuard.isAllowed(host) {
                host = sourceHost
            }
            guard LANGuard.isAllowed(host) else { continue }

            devices[packet.id] = PeerDevice(
                id: packet.id,
                name: packet.name,
                host: host,
                port: packet.port == 0 ? OsbridgeProtocol.transferPort : packet.port,
                platform: DevicePlatform.from(packet.platform),
                lastSeen: Date(),
                isOnline: true
            )
            publish()
        }
    }

    private func pruneDevices() {
        let now = Date()
        var changed = false
        for (id, device) in devices {
            let age = now.timeIntervalSince(device.lastSeen)
            if age > OsbridgeProtocol.removeOfflineAfter {
                devices.removeValue(forKey: id)
                changed = true
            } else if age > OsbridgeProtocol.offlineAfter, device.isOnline {
                var updated = device
                updated.isOnline = false
                devices[id] = updated
                changed = true
            }
        }
        if changed { publish() }
    }

    private func publish() {
        let list = devices.values.sorted { lhs, rhs in
            if lhs.isOnline != rhs.isOnline { return lhs.isOnline && !rhs.isOnline }
            return lhs.name.localizedCompare(rhs.name) == .orderedAscending
        }
        onDevicesChanged?(list)
    }
}
