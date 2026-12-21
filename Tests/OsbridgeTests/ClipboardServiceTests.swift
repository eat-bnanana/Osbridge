import AppKit
import Foundation
import Testing
@testable import Osbridge

struct ClipboardServiceTests {
    @Test func readsPlainText() throws {
        var payload = ClipboardPayload()
        payload.text = "hello clipboard"
        payload.hasItems = true

        let snapshot = ClipboardService.snapshot(from: payload)
        #expect(snapshot.kind == .text)
        #expect(snapshot.preview == "hello clipboard")
        #expect(snapshot.isSendable)

        let directory = try makeDirectory()
        let items = try ClipboardService.materialize(payload, into: directory)
        #expect(items.count == 1)
        #expect(items[0].url.pathExtension == "txt")
        #expect(try String(contentsOf: items[0].url, encoding: .utf8) == "hello clipboard")
    }

    @Test func readsCopiedFiles() throws {
        let directory = try makeDirectory()
        let fileURL = directory.appendingPathComponent("note.txt")
        try "from finder".write(to: fileURL, atomically: true, encoding: .utf8)

        var payload = ClipboardPayload()
        payload.fileURLs = [fileURL]
        payload.hasItems = true

        let snapshot = ClipboardService.snapshot(from: payload)
        #expect(snapshot.kind == .files)
        #expect(snapshot.itemCount == 1)
        #expect(snapshot.preview == "note.txt")

        let items = try ClipboardService.materialize(payload, into: directory.appendingPathComponent("out", isDirectory: true))
        #expect(items.map(\.url.lastPathComponent) == ["note.txt"])
    }

    @Test func readsImageAsPNG() throws {
        let image = NSImage(size: NSSize(width: 12, height: 8))
        image.lockFocus()
        NSColor.systemBlue.setFill()
        NSBezierPath(rect: NSRect(x: 0, y: 0, width: 12, height: 8)).fill()
        image.unlockFocus()
        let png = try #require(ClipboardService.pngData(from: image))

        var payload = ClipboardPayload()
        payload.imageData = png
        payload.imageFileExtension = "png"
        payload.imagePreview = "12 × 8"
        payload.hasItems = true

        let snapshot = ClipboardService.snapshot(from: payload)
        #expect(snapshot.kind == .image)
        #expect(snapshot.isSendable)

        let directory = try makeDirectory()
        let items = try ClipboardService.materialize(payload, into: directory)
        #expect(items.count == 1)
        #expect(items[0].url.pathExtension == "png")
        #expect(items[0].size > 0)
    }

    @Test func prefersFilesOverText() throws {
        let directory = try makeDirectory()
        let fileURL = directory.appendingPathComponent("photo.png")
        try Data([0x89, 0x50, 0x4E, 0x47]).write(to: fileURL)

        var payload = ClipboardPayload()
        payload.fileURLs = [fileURL]
        payload.text = "photo.png"
        payload.hasItems = true

        #expect(ClipboardService.snapshot(from: payload).kind == .files)
    }

    @Test func emptyClipboardThrows() {
        let payload = ClipboardPayload()
        let snapshot = ClipboardService.snapshot(from: payload)
        #expect(snapshot.kind == .empty)
        #expect(snapshot.isSendable == false)
        #expect(throws: OsbridgeError.self) {
            try ClipboardService.materialize(payload, into: FileManager.default.temporaryDirectory)
        }
    }

    @Test func unsupportedClipboardThrows() {
        var payload = ClipboardPayload()
        payload.hasItems = true
        #expect(ClipboardService.snapshot(from: payload).kind == .unsupported)
        #expect(throws: OsbridgeError.self) {
            try ClipboardService.materialize(payload, into: FileManager.default.temporaryDirectory)
        }
    }

    private func makeDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("osbridge-clipboard-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
