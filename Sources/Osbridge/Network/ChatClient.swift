import Foundation

enum ChatClient {
    static func send(_ packet: ChatPacket, to device: PeerDevice) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try sendSync(packet, to: device)
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private static func sendSync(_ packet: ChatPacket, to device: PeerDevice) throws {
        let body = try JSONEncoder().encode(packet)
        let response = try LANHTTPClient.post(
            host: device.host,
            port: device.port == 0 ? OsbridgeProtocol.transferPort : device.port,
            path: OsbridgeProtocol.chatPath,
            headers: [
                "Content-Type": "application/json",
                "X-Sender": FilenameCodec.encode(packet.senderName),
                "X-Sender-Id": packet.senderId
            ],
            body: body,
            connectTimeout: 3,
            ioTimeout: 6
        )
        if response.status == 404 {
            throw OsbridgeError.chatUnsupported
        }
        guard (200...299).contains(response.status) else {
            throw OsbridgeError.http(response.status, L10n.current.chatSendFailed)
        }
    }
}
