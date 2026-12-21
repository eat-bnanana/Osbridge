import Foundation

enum HistoryStore {
    static func fileURL() -> URL {
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        let folder = root.appendingPathComponent("Osbridge", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("history.json")
    }

    static func load() -> [TransferRecord] {
        let url = fileURL()
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([TransferRecord].self, from: data)) ?? []
    }

    static func save(_ records: [TransferRecord]) {
        let url = fileURL()
        let trimmed = Array(records.prefix(200))
        if let data = try? JSONEncoder().encode(trimmed) {
            try? data.write(to: url, options: .atomic)
        }
    }
}
