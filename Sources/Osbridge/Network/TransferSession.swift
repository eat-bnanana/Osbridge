import Darwin
import Foundation

final class TransferSession: @unchecked Sendable {
    private let lock = NSLock()
    private var fd: Int32 = -1
    private var cancelled = false

    var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    func attach(_ fd: Int32) {
        lock.lock()
        self.fd = fd
        let shouldCancel = cancelled
        lock.unlock()
        if shouldCancel {
            shutdown(fd, SHUT_RDWR)
        }
    }

    func detach() {
        lock.lock()
        fd = -1
        lock.unlock()
    }

    func cancel() {
        lock.lock()
        cancelled = true
        let current = fd
        lock.unlock()
        if current >= 0 {
            shutdown(current, SHUT_RDWR)
        }
    }
}
