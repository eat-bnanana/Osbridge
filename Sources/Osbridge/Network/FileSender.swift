import Foundation
import Network

enum FileSender {
    static func send(
        fileURL: URL,
        remoteName: String,
        to device: PeerDevice,
        senderName: String,
        senderId: String,
        onProgress: @escaping (Int64) -> Void
    ) async throws {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw OsbridgeError.io(CopyText.fileMissing)
        }
        let size = Int64((try fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        let connection = NWConnection(
            host: NWEndpoint.Host(device.host),
            port: NWEndpoint.Port(rawValue: device.port) ?? 48921,
            using: .tcp
        )
        try await start(connection)
        defer { connection.cancel() }

        let safeName = (try? FilenameCodec.sanitize(remoteName)) ?? fileURL.lastPathComponent
        var header = "POST \(OsbridgeProtocol.receivePath) HTTP/1.1\r\n"
        header += "Host: \(device.host):\(device.port)\r\n"
        header += "Content-Type: application/octet-stream\r\n"
        header += "Content-Length: \(size)\r\n"
        header += "X-File-Name: \(FilenameCodec.encode(safeName))\r\n"
        header += "X-Sender: \(FilenameCodec.encode(senderName))\r\n"
        header += "X-Sender-Id: \(senderId)\r\n"
        header += "Connection: close\r\n\r\n"
        try await send(connection, data: Data(header.utf8))

        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        var sent: Int64 = 0
        while true {
            let chunk = try handle.read(upToCount: 256 * 1024) ?? Data()
            if chunk.isEmpty { break }
            try await send(connection, data: chunk)
            sent += Int64(chunk.count)
            onProgress(sent)
        }

        let response = try await readResponse(connection)
        guard response.status == 201 else {
            if response.status == 403 {
                throw OsbridgeError.http(response.status, L10n.current.transferRejected)
            }
            throw OsbridgeError.http(response.status, CopyText.sendFailed)
        }
    }

    private static func start(_ connection: NWConnection) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    connection.stateUpdateHandler = nil
                    continuation.resume()
                case .failed(let error):
                    connection.stateUpdateHandler = nil
                    continuation.resume(throwing: error)
                case .cancelled:
                    connection.stateUpdateHandler = nil
                    continuation.resume(throwing: OsbridgeError.network(CopyText.connectFailed))
                default:
                    break
                }
            }
            connection.start(queue: .global(qos: .userInitiated))
        }
    }

    private static func send(_ connection: NWConnection, data: Data) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            connection.send(content: data, completion: .contentProcessed { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            })
        }
    }

    private static func readResponse(_ connection: NWConnection) async throws -> (status: Int, body: String) {
        var buffer = Data()
        while buffer.range(of: Data("\r\n\r\n".utf8)) == nil {
            let chunk = try await receive(connection)
            if chunk.isEmpty { break }
            buffer.append(chunk)
        }
        guard let range = buffer.range(of: Data("\r\n\r\n".utf8)),
              let header = String(data: buffer.subdata(in: buffer.startIndex..<range.lowerBound), encoding: .utf8),
              let statusLine = header.split(separator: "\r\n").first
        else {
            throw OsbridgeError.network(CopyText.sendFailed)
        }
        let parts = statusLine.split(separator: " ")
        let status = parts.count >= 2 ? Int(parts[1]) ?? 0 : 0
        var body = buffer.subdata(in: range.upperBound..<buffer.endIndex)
        if let lengthLine = header.split(separator: "\r\n").first(where: { $0.lowercased().hasPrefix("content-length:") }) {
            let length = Int(lengthLine.split(separator: ":")[1].trimmingCharacters(in: .whitespaces)) ?? 0
            while body.count < length {
                let chunk = try await receive(connection)
                if chunk.isEmpty { break }
                body.append(chunk)
            }
        }
        return (status, String(data: body, encoding: .utf8) ?? "")
    }

    private static func receive(_ connection: NWConnection) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { data, _, isComplete, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if let data, !data.isEmpty {
                    continuation.resume(returning: data)
                } else if isComplete {
                    continuation.resume(returning: Data())
                } else {
                    continuation.resume(returning: Data())
                }
            }
        }
    }
}
