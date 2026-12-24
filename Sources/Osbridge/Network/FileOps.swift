import Foundation

struct LocalFileItem {
    var url: URL
    var relativePath: String
    var size: Int64
    var isDirectory: Bool
}

enum FileOps {
    static func collectItems(from urls: [URL]) throws -> [LocalFileItem] {
        var items: [LocalFileItem] = []
        let fm = FileManager.default

        for url in urls {
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }

            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { continue }

            if isDir.boolValue {
                try appendDirectory(url, rootName: url.lastPathComponent, into: &items)
            } else {
                let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
                items.append(
                    LocalFileItem(
                        url: url,
                        relativePath: url.lastPathComponent,
                        size: size,
                        isDirectory: false
                    )
                )
            }
        }

        if items.isEmpty {
            throw OsbridgeError.io(L10n.current.noSendableFiles)
        }
        return items
    }

    static func destinationURL(in directory: URL, relativePath: String) -> URL {
        relativePath.split(separator: "/").reduce(directory) { partial, component in
            partial.appendingPathComponent(String(component), isDirectory: false)
        }
    }

    static func uniqueDestination(in directory: URL, relativePath: String) -> URL {
        let destination = destinationURL(in: directory, relativePath: relativePath)
        if !FileManager.default.fileExists(atPath: destination.path) {
            return destination
        }

        let parent = destination.deletingLastPathComponent()
        let ext = destination.pathExtension
        let base = destination.deletingPathExtension().lastPathComponent
        var index = 1
        while true {
            let name = ext.isEmpty ? "\(base) (\(index))" : "\(base) (\(index)).\(ext)"
            let candidate = parent.appendingPathComponent(name)
            if !FileManager.default.fileExists(atPath: candidate.path) {
                return candidate
            }
            index += 1
        }
    }

    static func defaultDownloadDirectory() -> URL {
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Downloads")
        let folder = downloads.appendingPathComponent("Osbridge", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    static func containsDirectory(_ urls: [URL]) -> Bool {
        urls.contains { url in
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }
            var isDir: ObjCBool = false
            return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
        }
    }

    static func oversizedFiles(in items: [LocalFileItem]) -> [LocalFileItem] {
        items.filter { !$0.isDirectory && !OsbridgeProtocol.isFileSizeAllowed($0.size) }
    }

    static func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB, .useBytes]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }

    private static func appendDirectory(_ directory: URL, rootName: String, into items: inout [LocalFileItem]) throws {
        items.append(
            LocalFileItem(url: directory, relativePath: rootName, size: 0, isDirectory: true)
        )

        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        let rootPath = directory.resolvingSymlinksInPath().path
        let rootPrefix = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
        for case let fileURL as URL in enumerator {
            let values = try fileURL.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey])
            let resolved = fileURL.resolvingSymlinksInPath().path
            guard resolved.hasPrefix(rootPrefix) else { continue }
            let relative = String(resolved.dropFirst(rootPrefix.count))
            let path = rootName + "/" + relative.replacingOccurrences(of: "\\", with: "/")
            if values.isDirectory == true {
                items.append(LocalFileItem(url: fileURL, relativePath: path, size: 0, isDirectory: true))
            } else {
                items.append(
                    LocalFileItem(
                        url: fileURL,
                        relativePath: path,
                        size: Int64(values.fileSize ?? 0),
                        isDirectory: false
                    )
                )
            }
        }
    }
}
