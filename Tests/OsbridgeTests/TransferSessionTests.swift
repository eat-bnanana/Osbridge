import Darwin
import Foundation
import Testing
@testable import Osbridge

struct TransferSessionTests {
    @Test func timesOutWhenPeerNeverResponds() throws {
        let server = try SilentHTTPServer()
        defer { server.stop() }

        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("osbridge-timeout-\(UUID().uuidString).txt")
        try "timeout".write(to: fileURL, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: fileURL) }

        let started = Date()
        do {
            _ = try LANHTTPClient.postFile(
                host: "127.0.0.1",
                port: server.port,
                path: "/api/inbox",
                headers: [
                    "X-File-Name": "timeout.txt",
                    "X-Sender": "Test",
                    "X-Sender-Id": "test"
                ],
                fileURL: fileURL,
                size: 7,
                connectTimeout: 2,
                sendTimeout: 2,
                responseTimeout: 1,
                onProgress: { _ in }
            )
            Issue.record("Expected accept timeout")
        } catch let error as OsbridgeError {
            guard case .acceptTimedOut = error else {
                Issue.record("Unexpected error \(error)")
                return
            }
        }
        #expect(Date().timeIntervalSince(started) < 4)
    }

    @Test func cancelStopsWaitingForAccept() throws {
        let server = try SilentHTTPServer()
        defer { server.stop() }

        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("osbridge-cancel-\(UUID().uuidString).txt")
        try "cancel".write(to: fileURL, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: fileURL) }

        let session = TransferSession()
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.3) {
            session.cancel()
        }

        let started = Date()
        do {
            _ = try LANHTTPClient.postFile(
                host: "127.0.0.1",
                port: server.port,
                path: "/api/inbox",
                headers: [
                    "X-File-Name": "cancel.txt",
                    "X-Sender": "Test",
                    "X-Sender-Id": "test"
                ],
                fileURL: fileURL,
                size: 6,
                connectTimeout: 2,
                sendTimeout: 2,
                responseTimeout: 8,
                session: session,
                onProgress: { _ in }
            )
            Issue.record("Expected cancellation")
        } catch let error as OsbridgeError {
            guard case .cancelled = error else {
                Issue.record("Unexpected error \(error)")
                return
            }
        }
        #expect(Date().timeIntervalSince(started) < 3)
    }
}

private final class SilentHTTPServer: @unchecked Sendable {
    let port: UInt16
    private let listenFD: Int32
    private let queue = DispatchQueue(label: "osbridge.test.silent-http")
    private var stopped = false

    init() throws {
        let fd = socket(AF_INET, SOCK_STREAM, IPPROTO_TCP)
        guard fd >= 0 else { throw OsbridgeError.network("socket") }
        var reuse: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &reuse, socklen_t(MemoryLayout<Int32>.size))

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = 0
        addr.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))
        let bindResult = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bindResult == 0, listen(fd, 1) == 0 else {
            close(fd)
            throw OsbridgeError.network("bind")
        }

        var bound = sockaddr_in()
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        let nameResult = withUnsafeMutablePointer(to: &bound) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                getsockname(fd, $0, &length)
            }
        }
        guard nameResult == 0 else {
            close(fd)
            throw OsbridgeError.network("getsockname")
        }

        listenFD = fd
        port = UInt16(bigEndian: bound.sin_port)
        queue.async { [weak self] in
            self?.acceptLoop()
        }
    }

    func stop() {
        stopped = true
        close(listenFD)
    }

    private func acceptLoop() {
        while !stopped {
            let client = accept(listenFD, nil, nil)
            if client < 0 { return }
            queue.async {
                var buffer = [UInt8](repeating: 0, count: 4096)
                while recv(client, &buffer, buffer.count, 0) > 0 {}
                close(client)
            }
        }
    }
}
