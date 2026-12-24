import Foundation

enum FileSender {
    static func send(
        fileURL: URL,
        remoteName: String,
        to device: PeerDevice,
        senderName: String,
        senderId: String,
        session: TransferSession? = nil,
        onProgress: @escaping (Int64) -> Void
    ) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try sendSync(
                        fileURL: fileURL,
                        remoteName: remoteName,
                        to: device,
                        senderName: senderName,
                        senderId: senderId,
                        session: session,
                        onProgress: onProgress
                    )
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private static func sendSync(
        fileURL: URL,
        remoteName: String,
        to device: PeerDevice,
        senderName: String,
        senderId: String,
        session: TransferSession?,
        onProgress: @escaping (Int64) -> Void
    ) throws {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw OsbridgeError.io(CopyText.fileMissing)
        }
        let size = Int64((try fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        guard OsbridgeProtocol.isFileSizeAllowed(size) else {
            throw OsbridgeError.fileTooLarge
        }
        let safeName = (try? FilenameCodec.sanitize(remoteName)) ?? fileURL.lastPathComponent
        let response = try LANHTTPClient.postFile(
            host: device.host,
            port: device.port == 0 ? OsbridgeProtocol.transferPort : device.port,
            path: OsbridgeProtocol.receivePath,
            headers: [
                "Content-Type": "application/octet-stream",
                "X-File-Name": FilenameCodec.encode(safeName),
                "X-Sender": FilenameCodec.encode(senderName),
                "X-Sender-Id": senderId
            ],
            fileURL: fileURL,
            size: size,
            connectTimeout: 5,
            sendTimeout: 30,
            responseTimeout: OsbridgeProtocol.acceptResponseTimeout,
            session: session,
            onProgress: onProgress
        )
        if response.status == 403 {
            throw OsbridgeError.http(response.status, L10n.current.transferRejected)
        }
        if response.status == 413 {
            throw OsbridgeError.fileTooLarge
        }
        guard response.status == 201 || response.status == 200 else {
            throw OsbridgeError.http(response.status, CopyText.sendFailed)
        }
    }
}
