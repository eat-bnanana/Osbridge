import Foundation

enum SelfTest {
    static func run() async -> Bool {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("osbridge-self-test-\(UUID().uuidString)", isDirectory: true)
        let sendDir = root.appendingPathComponent("send", isDirectory: true)
        let recvDir = root.appendingPathComponent("recv", isDirectory: true)

        do {
            try fm.createDirectory(at: sendDir, withIntermediateDirectories: true)
            try fm.createDirectory(at: recvDir, withIntermediateDirectories: true)

            let fileURL = sendDir.appendingPathComponent("hello.txt")
            let payload = "Osbridge self-test \(UUID().uuidString)"
            try payload.write(to: fileURL, atomically: true, encoding: .utf8)

            let folder = sendDir.appendingPathComponent("Docs", isDirectory: true)
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            try "nested".write(to: folder.appendingPathComponent("note.txt"), atomically: true, encoding: .utf8)

            let inbox = HTTPInboxServer(downloadDirectory: recvDir)
            inbox.autoReceive = true
            let chatBox = ChatBox()
            inbox.onChat = { packet in
                chatBox.packet = packet
            }
            let port: UInt16 = try await withCheckedThrowingContinuation { continuation in
                inbox.onReady = { continuation.resume(returning: $0) }
                inbox.onFailed = { continuation.resume(throwing: OsbridgeError.network($0)) }
                inbox.start(port: 0)
            }

            let device = PeerDevice(
                id: "loopback",
                name: "Loopback",
                host: "127.0.0.1",
                port: port,
                platform: .darwin,
                lastSeen: Date(),
                isOnline: true
            )

            let items = try FileOps.collectItems(from: [fileURL, folder]).filter { !$0.isDirectory }
            for item in items {
                try await FileSender.send(
                    fileURL: item.url,
                    remoteName: item.relativePath,
                    to: device,
                    senderName: "SelfTest",
                    senderId: "self-test",
                    onProgress: { _ in }
                )
            }

            let receivedFile = try String(contentsOf: FileOps.destinationURL(in: recvDir, relativePath: "hello.txt"), encoding: .utf8)
            let receivedNested = try String(contentsOf: FileOps.destinationURL(in: recvDir, relativePath: "note.txt"), encoding: .utf8)

            let chatText = "chat-\(UUID().uuidString)"
            let chatPacket = ChatPacket(
                type: OsbridgeProtocol.chatType,
                id: UUID().uuidString,
                senderId: "self-test",
                senderName: "SelfTest",
                text: chatText,
                at: Int64(Date().timeIntervalSince1970 * 1000)
            )
            try await ChatClient.send(chatPacket, to: device)
            inbox.stop()

            if receivedFile == payload && receivedNested == "nested" && chatBox.packet?.text == chatText {
                fputs("SELF-TEST PASS\n", stdout)
                return true
            }
            fputs("SELF-TEST FAIL content mismatch\n", stderr)
            return false
        } catch {
            fputs("SELF-TEST FAIL \(error.localizedDescription)\n", stderr)
            return false
        }
    }
}

private final class ChatBox: @unchecked Sendable {
    var packet: ChatPacket?
}
