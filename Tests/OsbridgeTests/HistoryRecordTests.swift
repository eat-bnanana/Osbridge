import Foundation
import Testing
@testable import Osbridge

struct HistoryRecordTests {
    @Test func decodesLegacyHistoryWithoutLocalFileDeleted() throws {
        let record = TransferRecord(
            id: UUID(),
            peerName: "MacBook",
            peerId: "peer-1",
            direction: .receiving,
            fileName: "photo.jpg",
            fileCount: 1,
            totalBytes: 1200,
            transferredBytes: 1200,
            status: .completed,
            startedAt: Date(timeIntervalSince1970: 1_710_000_000),
            finishedAt: Date(timeIntervalSince1970: 1_710_000_010),
            errorMessage: nil,
            savedPath: "/tmp/photo.jpg",
            sourcePaths: []
        )
        let data = try JSONEncoder().encode(record)
        var json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        json.removeValue(forKey: "localFileDeleted")
        let stripped = try JSONSerialization.data(withJSONObject: json)
        let decoded = try JSONDecoder().decode(TransferRecord.self, from: stripped)
        #expect(decoded.localFileDeleted == false)
        #expect(decoded.savedPath == "/tmp/photo.jpg")
    }

    @Test func persistsLocalFileDeletedFlag() throws {
        var record = TransferRecord(
            id: UUID(),
            peerName: "MacBook",
            peerId: "peer-1",
            direction: .receiving,
            fileName: "photo.jpg",
            fileCount: 1,
            totalBytes: 1200,
            transferredBytes: 1200,
            status: .completed,
            startedAt: Date(timeIntervalSince1970: 1_710_000_000),
            finishedAt: Date(timeIntervalSince1970: 1_710_000_010),
            errorMessage: nil,
            savedPath: "/tmp/photo.jpg",
            sourcePaths: []
        )
        record.localFileDeleted = true
        let decoded = try JSONDecoder().decode(TransferRecord.self, from: JSONEncoder().encode(record))
        #expect(decoded.localFileDeleted)
    }
}
