import Foundation
import Testing
@testable import Osbridge

struct FileOpsTests {
    @Test func detectsDirectoriesAndOversizedFiles() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("osbridge-fileops-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let fileURL = root.appendingPathComponent("note.txt")
        try "hello".write(to: fileURL, atomically: true, encoding: .utf8)
        let folder = root.appendingPathComponent("Docs", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        #expect(FileOps.containsDirectory([fileURL]) == false)
        #expect(FileOps.containsDirectory([folder]))

        let small = LocalFileItem(url: fileURL, relativePath: "note.txt", size: 5, isDirectory: false)
        let huge = LocalFileItem(
            url: fileURL,
            relativePath: "huge.bin",
            size: OsbridgeProtocol.maxFileBytes + 1,
            isDirectory: false
        )
        #expect(FileOps.oversizedFiles(in: [small, huge]).map(\.relativePath) == ["huge.bin"])
    }
}
