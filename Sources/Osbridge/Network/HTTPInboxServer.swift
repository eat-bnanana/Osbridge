import Foundation
import Network

final class HTTPInboxServer: @unchecked Sendable {
    struct IncomingFile {
        var senderName: String
        var senderId: String
        var fileName: String
        var size: Int64
        var savedURL: URL
    }

    var onReady: ((UInt16) -> Void)?
    var onFailed: ((String) -> Void)?
    var onReceived: ((IncomingFile) -> Void)?
    var onChat: ((ChatPacket) -> Void)?
    var onReceiveFailed: ((String) -> Void)?
    var onConfirm: ((IncomingReceiveRequest) async -> ReceiveDecision)?
    var onConfirmAborted: ((UUID) -> Void)?
    var shouldAutoReceive: ((String) -> Bool)?
    var autoReceive = false
    var downloadDirectory: URL

    private let queue = DispatchQueue(label: "osbridge.inbox")
    private var listener: NWListener?

    init(downloadDirectory: URL) {
        self.downloadDirectory = downloadDirectory
    }

    func start(port: UInt16 = OsbridgeProtocol.transferPort) {
        do {
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            let listenPort = port == 0 ? NWEndpoint.Port.any : (NWEndpoint.Port(rawValue: port) ?? .any)
            let listener = try NWListener(using: params, on: listenPort)
            listener.stateUpdateHandler = { [weak self] state in
                switch state {
                case .ready:
                    self?.onReady?(listener.port?.rawValue ?? port)
                case .failed:
                    self?.onFailed?(CopyText.inboxFailed)
                default:
                    break
                }
            }
            listener.newConnectionHandler = { [weak self] connection in
                self?.handle(connection)
            }
            listener.start(queue: queue)
            self.listener = listener
        } catch {
            onFailed?(CopyText.inboxFailed)
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
    }

    private func handle(_ connection: NWConnection) {
        connection.start(queue: queue)
        if !isLANConnection(connection) {
            respond(connection, status: 403, body: #"{"ok":false,"error":"lan only"}"#)
            return
        }
        receiveHeaders(on: connection, buffer: Data())
    }

    private func isLANConnection(_ connection: NWConnection) -> Bool {
        switch connection.endpoint {
        case .hostPort(let host, _):
            return LANGuard.isAllowed("\(host)")
        default:
            return true
        }
    }

    private func receiveHeaders(on connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if error != nil {
                connection.cancel()
                return
            }
            var next = buffer
            if let data { next.append(data) }
            if let range = next.range(of: Data("\r\n\r\n".utf8)) {
                let headerData = next.subdata(in: next.startIndex..<range.lowerBound)
                let leftover = next.subdata(in: range.upperBound..<next.endIndex)
                self.process(connection: connection, headerData: headerData, leftover: leftover)
                return
            }
            if isComplete || next.count > 64 * 1024 {
                self.respond(connection, status: 400, body: #"{"ok":false}"#)
                return
            }
            self.receiveHeaders(on: connection, buffer: next)
        }
    }

    private func process(connection: NWConnection, headerData: Data, leftover: Data) {
        guard let headerText = String(data: headerData, encoding: .utf8) else {
            respond(connection, status: 400, body: #"{"ok":false}"#)
            return
        }
        let lines = headerText.split(separator: "\r\n", omittingEmptySubsequences: false).map(String.init)
        guard let requestLine = lines.first else {
            respond(connection, status: 400, body: #"{"ok":false}"#)
            return
        }
        let parts = requestLine.split(separator: " ")
        guard parts.count >= 2, parts[0] == "POST" else {
            respond(connection, status: 404, body: #"{"ok":false}"#)
            return
        }
        let path = String(parts[1])
        if path.hasPrefix(OsbridgeProtocol.chatPath) {
            handleChat(connection: connection, headerText: headerText, leftover: leftover)
            return
        }
        guard path.hasPrefix(OsbridgeProtocol.receivePath) else {
            respond(connection, status: 404, body: #"{"ok":false}"#)
            return
        }

        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            guard let idx = line.firstIndex(of: ":") else { continue }
            let key = line[..<idx].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: idx)...].trimmingCharacters(in: .whitespaces)
            headers[key] = value
        }

        guard
            let lengthText = headers["content-length"],
            let contentLength = Int64(lengthText),
            contentLength >= 0,
            let rawName = headers["x-file-name"],
            let sender = headers["x-sender"],
            let senderId = headers["x-sender-id"]
        else {
            respond(connection, status: 400, body: #"{"ok":false,"error":"missing headers"}"#)
            return
        }

        if !OsbridgeProtocol.isFileSizeAllowed(contentLength) {
            respond(connection, status: 413, body: #"{"ok":false,"error":"too large"}"#)
            return
        }

        let fileName: String
        do {
            fileName = try FilenameCodec.sanitize(rawName)
        } catch {
            respond(connection, status: 400, body: #"{"ok":false,"error":"invalid filename"}"#)
            return
        }

        do {
            try FileManager.default.createDirectory(at: downloadDirectory, withIntermediateDirectories: true)
            let tempURL = downloadDirectory.appendingPathComponent(".osbridge-\(UUID().uuidString).part")
            FileManager.default.createFile(atPath: tempURL.path, contents: nil)
            let handle = try FileHandle(forWritingTo: tempURL)
            if !leftover.isEmpty {
                try handle.write(contentsOf: leftover)
            }
            let already = Int64(leftover.count)
            streamBody(
                connection: connection,
                handle: handle,
                tempURL: tempURL,
                remaining: contentLength - already,
                received: already,
                fileName: fileName,
                senderName: FilenameCodec.decode(sender),
                senderId: senderId,
                expected: contentLength
            )
        } catch {
            respond(connection, status: 500, body: #"{"ok":false}"#)
        }
    }

    private func streamBody(
        connection: NWConnection,
        handle: FileHandle,
        tempURL: URL,
        remaining: Int64,
        received: Int64,
        fileName: String,
        senderName: String,
        senderId: String,
        expected: Int64
    ) {
        if remaining <= 0 {
            finish(
                connection: connection,
                handle: handle,
                tempURL: tempURL,
                fileName: fileName,
                senderName: senderName,
                senderId: senderId,
                expected: expected,
                received: received
            )
            return
        }

        let chunk = min(Int(remaining), 256 * 1024)
        connection.receive(minimumIncompleteLength: 1, maximumLength: chunk) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if error != nil {
                try? handle.close()
                try? FileManager.default.removeItem(at: tempURL)
                connection.cancel()
                return
            }
            do {
                if let data, !data.isEmpty {
                    try handle.write(contentsOf: data)
                    let nextReceived = received + Int64(data.count)
                    self.streamBody(
                        connection: connection,
                        handle: handle,
                        tempURL: tempURL,
                        remaining: remaining - Int64(data.count),
                        received: nextReceived,
                        fileName: fileName,
                        senderName: senderName,
                        senderId: senderId,
                        expected: expected
                    )
                    return
                }
                if isComplete {
                    self.finish(
                        connection: connection,
                        handle: handle,
                        tempURL: tempURL,
                        fileName: fileName,
                        senderName: senderName,
                        senderId: senderId,
                        expected: expected,
                        received: received
                    )
                    return
                }
                self.streamBody(
                    connection: connection,
                    handle: handle,
                    tempURL: tempURL,
                    remaining: remaining,
                    received: received,
                    fileName: fileName,
                    senderName: senderName,
                    senderId: senderId,
                    expected: expected
                )
            } catch {
                try? handle.close()
                try? FileManager.default.removeItem(at: tempURL)
                self.respond(connection, status: 500, body: #"{"ok":false}"#)
            }
        }
    }

    private func finish(
        connection: NWConnection,
        handle: FileHandle,
        tempURL: URL,
        fileName: String,
        senderName: String,
        senderId: String,
        expected: Int64,
        received: Int64
    ) {
        do {
            try handle.close()
            guard received == expected else {
                try? FileManager.default.removeItem(at: tempURL)
                respond(connection, status: 400, body: #"{"ok":false,"error":"incomplete"}"#)
                return
            }
            let existing = FileOps.destinationURL(in: downloadDirectory, relativePath: fileName)
            let hasConflict = FileManager.default.fileExists(atPath: existing.path)
            Task {
                let decision: ReceiveDecision
                if self.autoReceive || self.shouldAutoReceive?(senderId) == true {
                    decision = .accept(overwrite: false)
                } else if let onConfirm = self.onConfirm {
                    let request = IncomingReceiveRequest(
                        id: UUID(),
                        senderName: senderName,
                        senderId: senderId,
                        fileName: fileName,
                        size: expected,
                        saveDirectory: self.downloadDirectory,
                        hasConflict: hasConflict,
                        expiresAt: Date().addingTimeInterval(OsbridgeProtocol.acceptTimeout)
                    )
                    self.watchDisconnect(connection, requestId: request.id)
                    decision = await onConfirm(request)
                } else {
                    decision = .reject
                }

                switch decision {
                case .reject:
                    try? FileManager.default.removeItem(at: tempURL)
                    self.respond(connection, status: 403, body: #"{"ok":false,"error":"rejected"}"#)
                case .accept(let overwrite):
                    do {
                        let destination: URL
                        if overwrite {
                            destination = existing
                            if FileManager.default.fileExists(atPath: destination.path) {
                                try FileManager.default.removeItem(at: destination)
                            }
                        } else {
                            destination = FileOps.uniqueDestination(in: self.downloadDirectory, relativePath: fileName)
                        }
                        try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
                        try FileManager.default.moveItem(at: tempURL, to: destination)
                        let payload = InboxSuccess(ok: true, name: destination.lastPathComponent, size: expected)
                        let body = String(data: try JSONEncoder().encode(payload), encoding: .utf8) ?? #"{"ok":true}"#
                        self.respond(connection, status: 201, body: body)
                        self.onReceived?(
                            IncomingFile(
                                senderName: senderName,
                                senderId: senderId,
                                fileName: destination.lastPathComponent,
                                size: expected,
                                savedURL: destination
                            )
                        )
                    } catch {
                        try? FileManager.default.removeItem(at: tempURL)
                        self.onReceiveFailed?(CopyText.receiveFailed)
                        self.respond(connection, status: 500, body: #"{"ok":false}"#)
                    }
                }
            }
        } catch {
            try? FileManager.default.removeItem(at: tempURL)
            onReceiveFailed?(CopyText.receiveFailed)
            respond(connection, status: 500, body: #"{"ok":false}"#)
        }
    }

    private func watchDisconnect(_ connection: NWConnection, requestId: UUID) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1) { [weak self] _, _, isComplete, error in
            guard isComplete || error != nil else { return }
            self?.onConfirmAborted?(requestId)
        }
    }

    private func handleChat(connection: NWConnection, headerText: String, leftover: Data) {
        let lines = headerText.split(separator: "\r\n", omittingEmptySubsequences: false).map(String.init)
        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            guard let idx = line.firstIndex(of: ":") else { continue }
            let key = line[..<idx].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: idx)...].trimmingCharacters(in: .whitespaces)
            headers[key] = value
        }
        guard
            let lengthText = headers["content-length"],
            let contentLength = Int(lengthText),
            contentLength >= 0
        else {
            respond(connection, status: 400, body: #"{"ok":false,"error":"missing headers"}"#)
            return
        }
        if contentLength > OsbridgeProtocol.maxChatBodyBytes {
            respond(connection, status: 413, body: #"{"ok":false,"error":"too large"}"#)
            return
        }
        readChatBody(connection: connection, buffer: leftover, remaining: contentLength - leftover.count, expected: contentLength)
    }

    private func readChatBody(connection: NWConnection, buffer: Data, remaining: Int, expected: Int) {
        if remaining <= 0 {
            finishChat(connection: connection, body: buffer.prefix(expected))
            return
        }
        connection.receive(minimumIncompleteLength: 1, maximumLength: remaining) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if error != nil {
                connection.cancel()
                return
            }
            var next = buffer
            if let data, !data.isEmpty {
                next.append(data)
            }
            let received = next.count
            if received >= expected {
                self.finishChat(connection: connection, body: next.prefix(expected))
                return
            }
            if isComplete {
                self.respond(connection, status: 400, body: #"{"ok":false,"error":"incomplete"}"#)
                return
            }
            self.readChatBody(connection: connection, buffer: next, remaining: expected - received, expected: expected)
        }
    }

    private func finishChat(connection: NWConnection, body: Data) {
        guard let packet = ChatPacket.parse(Data(body)) else {
            respond(connection, status: 400, body: #"{"ok":false,"error":"invalid chat"}"#)
            return
        }
        onChat?(packet)
        let payload = ChatSuccess(ok: true, id: packet.id)
        let response = (try? JSONEncoder().encode(payload)).flatMap { String(data: $0, encoding: .utf8) } ?? #"{"ok":true}"#
        respond(connection, status: 200, body: response)
    }

    private func respond(_ connection: NWConnection, status: Int, body: String) {
        let reason: String
        switch status {
        case 200: reason = "OK"
        case 201: reason = "Created"
        case 404: reason = "Not Found"
        case 413: reason = "Payload Too Large"
        default: reason = "Bad Request"
        }
        let payload = Data(body.utf8)
        var header = "HTTP/1.1 \(status) \(reason)\r\n"
        header += "Content-Type: application/json\r\n"
        header += "Content-Length: \(payload.count)\r\n"
        header += "Connection: close\r\n\r\n"
        var data = Data(header.utf8)
        data.append(payload)
        connection.send(content: data, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }
}
