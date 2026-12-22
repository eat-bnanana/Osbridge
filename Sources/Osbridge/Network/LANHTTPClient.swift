import Darwin
import Foundation

enum LANHTTPClient {
    struct Response {
        var status: Int
        var body: Data
    }

    static func post(
        host: String,
        port: UInt16,
        path: String,
        headers: [String: String],
        body: Data,
        connectTimeout: TimeInterval,
        ioTimeout: TimeInterval
    ) throws -> Response {
        let fd = try connect(host: host, port: port, timeout: connectTimeout)
        defer { close(fd) }
        try setTimeouts(fd, timeout: ioTimeout)

        var request = "POST \(path) HTTP/1.1\r\n"
        request += "Host: \(host):\(port)\r\n"
        for (key, value) in headers {
            request += "\(key): \(value)\r\n"
        }
        if headers.keys.contains(where: { $0.lowercased() == "content-length" }) == false {
            request += "Content-Length: \(body.count)\r\n"
        }
        if headers.keys.contains(where: { $0.lowercased() == "connection" }) == false {
            request += "Connection: close\r\n"
        }
        request += "\r\n"

        var payload = Data(request.utf8)
        payload.append(body)
        try writeAll(fd, payload)
        return try readResponse(fd)
    }

    static func postFile(
        host: String,
        port: UInt16,
        path: String,
        headers: [String: String],
        fileURL: URL,
        size: Int64,
        connectTimeout: TimeInterval,
        sendTimeout: TimeInterval,
        responseTimeout: TimeInterval,
        session: TransferSession? = nil,
        onProgress: @escaping (Int64) -> Void
    ) throws -> Response {
        try throwIfCancelled(session)
        let fd = try connect(host: host, port: port, timeout: connectTimeout, session: session)
        session?.attach(fd)
        defer {
            session?.detach()
            close(fd)
        }
        try setNonBlocking(fd)
        try throwIfCancelled(session)

        var request = "POST \(path) HTTP/1.1\r\n"
        request += "Host: \(host):\(port)\r\n"
        for (key, value) in headers {
            request += "\(key): \(value)\r\n"
        }
        request += "Content-Length: \(size)\r\n"
        request += "Connection: close\r\n\r\n"
        try writeAll(fd, Data(request.utf8), idleTimeout: sendTimeout, session: session)

        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        var sent: Int64 = 0
        while true {
            try throwIfCancelled(session)
            let chunk = try handle.read(upToCount: 256 * 1024) ?? Data()
            if chunk.isEmpty { break }
            try writeAll(fd, chunk, idleTimeout: sendTimeout, session: session)
            sent += Int64(chunk.count)
            onProgress(sent)
        }

        return try readResponse(fd, timeout: responseTimeout, session: session, timedOutError: OsbridgeError.acceptTimedOut)
    }

    private static func connect(host: String, port: UInt16, timeout: TimeInterval, session: TransferSession? = nil) throws -> Int32 {
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        guard inet_pton(AF_INET, host, &addr.sin_addr) == 1 else {
            throw OsbridgeError.network(CopyText.connectFailed)
        }

        let fd = socket(AF_INET, SOCK_STREAM, IPPROTO_TCP)
        guard fd >= 0 else {
            throw OsbridgeError.network(CopyText.connectFailed)
        }

        var nosig: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &nosig, socklen_t(MemoryLayout<Int32>.size))

        let flags = fcntl(fd, F_GETFL, 0)
        _ = fcntl(fd, F_SETFL, flags | O_NONBLOCK)

        let result = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        if result != 0 && errno != EINPROGRESS {
            close(fd)
            throw OsbridgeError.network(CopyText.connectFailed)
        }
        if result != 0 {
            do {
                try wait(fd, events: Int16(POLLOUT), timeout: timeout, session: session, timedOutError: OsbridgeError.network(CopyText.connectFailed))
            } catch {
                close(fd)
                throw error
            }
            var socketError: Int32 = 0
            var length = socklen_t(MemoryLayout<Int32>.size)
            getsockopt(fd, SOL_SOCKET, SO_ERROR, &socketError, &length)
            if socketError != 0 {
                close(fd)
                throw OsbridgeError.network(CopyText.connectFailed)
            }
        }

        _ = fcntl(fd, F_SETFL, flags)
        return fd
    }

    private static func setNonBlocking(_ fd: Int32) throws {
        let flags = fcntl(fd, F_GETFL, 0)
        guard flags >= 0, fcntl(fd, F_SETFL, flags | O_NONBLOCK) == 0 else {
            throw OsbridgeError.network(CopyText.sendFailed)
        }
    }

    private static func throwIfCancelled(_ session: TransferSession?) throws {
        if session?.isCancelled == true {
            throw OsbridgeError.cancelled
        }
    }

    private static func wait(
        _ fd: Int32,
        events: Int16,
        timeout: TimeInterval,
        session: TransferSession?,
        timedOutError: Error
    ) throws {
        let deadline = Date().addingTimeInterval(max(timeout, 0.2))
        while true {
            try throwIfCancelled(session)
            let remaining = deadline.timeIntervalSinceNow
            if remaining <= 0 {
                throw timedOutError
            }
            var pfd = pollfd(fd: fd, events: events, revents: 0)
            let slice = Int32(min(remaining, 0.2) * 1000)
            let ready = poll(&pfd, 1, max(slice, 1))
            if ready > 0 {
                if (pfd.revents & events) != 0 {
                    return
                }
                if (pfd.revents & Int16(POLLERR | POLLHUP | POLLNVAL)) != 0 {
                    try throwIfCancelled(session)
                    throw OsbridgeError.network(CopyText.sendFailed)
                }
                return
            }
            if ready < 0 && errno != EINTR {
                try throwIfCancelled(session)
                throw OsbridgeError.network(CopyText.sendFailed)
            }
        }
    }

    private static func setTimeouts(_ fd: Int32, timeout: TimeInterval) throws {
        var tv = timeval(
            tv_sec: Int(timeout),
            tv_usec: Int32((timeout - floor(timeout)) * 1_000_000)
        )
        let size = socklen_t(MemoryLayout<timeval>.size)
        guard setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, size) == 0,
              setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, size) == 0
        else {
            throw OsbridgeError.network(CopyText.sendFailed)
        }
    }

    private static func writeAll(_ fd: Int32, _ data: Data) throws {
        try writeAll(fd, data, idleTimeout: 30, session: nil, blocking: true)
    }

    private static func writeAll(
        _ fd: Int32,
        _ data: Data,
        idleTimeout: TimeInterval,
        session: TransferSession?,
        blocking: Bool = false
    ) throws {
        try data.withUnsafeBytes { buffer in
            guard let base = buffer.baseAddress else { return }
            var sent = 0
            while sent < buffer.count {
                try throwIfCancelled(session)
                if !blocking {
                    try wait(fd, events: Int16(POLLOUT), timeout: idleTimeout, session: session, timedOutError: OsbridgeError.network(CopyText.sendFailed))
                }
                let n = Darwin.send(fd, base.advanced(by: sent), buffer.count - sent, 0)
                if n > 0 {
                    sent += n
                    continue
                }
                if n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR) {
                    continue
                }
                try throwIfCancelled(session)
                throw OsbridgeError.network(CopyText.sendFailed)
            }
        }
    }

    private static func readResponse(_ fd: Int32) throws -> Response {
        try readResponse(fd, timeout: 30, session: nil, timedOutError: OsbridgeError.network(CopyText.sendFailed), blocking: true)
    }

    private static func readResponse(
        _ fd: Int32,
        timeout: TimeInterval,
        session: TransferSession?,
        timedOutError: Error,
        blocking: Bool = false
    ) throws -> Response {
        var buffer = Data()
        while headerRange(in: buffer) == nil {
            let chunk = try readChunk(fd, timeout: timeout, session: session, timedOutError: timedOutError, blocking: blocking)
            if chunk.isEmpty { break }
            buffer.append(chunk)
            if buffer.count > 64 * 1024 {
                throw OsbridgeError.network(CopyText.sendFailed)
            }
        }
        guard let range = headerRange(in: buffer),
              let header = String(data: buffer.subdata(in: buffer.startIndex..<range.lowerBound), encoding: .utf8),
              let statusLine = header.split(whereSeparator: \.isNewline).first
        else {
            try throwIfCancelled(session)
            throw OsbridgeError.network(CopyText.sendFailed)
        }

        let parts = statusLine.split(separator: " ")
        let status = parts.count >= 2 ? Int(parts[1]) ?? 0 : 0
        var body = buffer.subdata(in: range.upperBound..<buffer.endIndex)
        if let length = contentLength(in: header) {
            while body.count < length {
                let chunk = try readChunk(fd, timeout: timeout, session: session, timedOutError: timedOutError, blocking: blocking)
                if chunk.isEmpty { break }
                body.append(chunk)
            }
        } else {
            while true {
                let chunk = try readChunk(fd, timeout: timeout, session: session, timedOutError: timedOutError, blocking: blocking)
                if chunk.isEmpty { break }
                body.append(chunk)
            }
        }
        return Response(status: status, body: body)
    }

    private static func headerRange(in buffer: Data) -> Range<Data.Index>? {
        if let range = buffer.range(of: Data("\r\n\r\n".utf8)) {
            return range
        }
        return buffer.range(of: Data("\n\n".utf8))
    }

    private static func contentLength(in header: String) -> Int? {
        for line in header.split(whereSeparator: \.isNewline) {
            let text = String(line)
            guard text.lowercased().hasPrefix("content-length:") else { continue }
            return Int(text.split(separator: ":", maxSplits: 1)[1].trimmingCharacters(in: .whitespaces))
        }
        return nil
    }

    private static func readChunk(_ fd: Int32) throws -> Data {
        try readChunk(fd, timeout: 30, session: nil, timedOutError: OsbridgeError.network(CopyText.sendFailed), blocking: true)
    }

    private static func readChunk(
        _ fd: Int32,
        timeout: TimeInterval,
        session: TransferSession?,
        timedOutError: Error,
        blocking: Bool
    ) throws -> Data {
        while true {
            try throwIfCancelled(session)
            if !blocking {
                try wait(fd, events: Int16(POLLIN), timeout: timeout, session: session, timedOutError: timedOutError)
            }
            var buffer = [UInt8](repeating: 0, count: 64 * 1024)
            let n = recv(fd, &buffer, buffer.count, 0)
            if n > 0 {
                return Data(buffer.prefix(n))
            }
            if n == 0 {
                return Data()
            }
            if errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR {
                continue
            }
            try throwIfCancelled(session)
            if errno == ETIMEDOUT {
                throw timedOutError
            }
            throw OsbridgeError.network(CopyText.sendFailed)
        }
    }
}
