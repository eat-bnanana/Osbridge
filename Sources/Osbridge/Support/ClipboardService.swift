import AppKit
import Foundation

enum ClipboardContentKind: String, Equatable {
    case empty
    case text
    case image
    case pdf
    case files
    case unsupported
}

struct ClipboardSnapshot: Equatable {
    var kind: ClipboardContentKind
    var preview: String
    var itemCount: Int
    var byteCount: Int64

    var isSendable: Bool {
        kind != .empty && kind != .unsupported
    }

    static let empty = ClipboardSnapshot(kind: .empty, preview: "", itemCount: 0, byteCount: 0)
}

struct ClipboardPayload: Equatable {
    var fileURLs: [URL] = []
    var pdfData: Data?
    var imageData: Data?
    var imageFileExtension: String = "png"
    var imagePreview: String = ""
    var text: String?
    var hasItems: Bool = false
}

enum ClipboardService {
    static func snapshot(from pasteboard: NSPasteboard = .general) -> ClipboardSnapshot {
        snapshot(from: payload(from: pasteboard))
    }

    static func snapshot(from payload: ClipboardPayload) -> ClipboardSnapshot {
        let files = existingFiles(payload.fileURLs)
        if !files.isEmpty {
            let names = files.map(\.lastPathComponent)
            let preview = names.prefix(3).joined(separator: "、")
            let extra = names.count > 3 ? "…" : ""
            let bytes = files.reduce(Int64(0)) { partial, url in
                partial + fileSize(at: url)
            }
            return ClipboardSnapshot(
                kind: .files,
                preview: preview + extra,
                itemCount: files.count,
                byteCount: bytes
            )
        }

        if let pdf = payload.pdfData, !pdf.isEmpty {
            return ClipboardSnapshot(kind: .pdf, preview: "PDF", itemCount: 1, byteCount: Int64(pdf.count))
        }

        if let image = payload.imageData, !image.isEmpty {
            return ClipboardSnapshot(
                kind: .image,
                preview: payload.imagePreview.isEmpty ? "PNG" : payload.imagePreview,
                itemCount: 1,
                byteCount: Int64(image.count)
            )
        }

        if let text = usableText(payload.text) {
            let collapsed = text
                .replacingOccurrences(of: "\r\n", with: "\n")
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let preview = collapsed.count > 80 ? String(collapsed.prefix(80)) + "…" : collapsed
            return ClipboardSnapshot(
                kind: .text,
                preview: preview,
                itemCount: 1,
                byteCount: Int64(text.utf8.count)
            )
        }

        if payload.hasItems {
            return ClipboardSnapshot(kind: .unsupported, preview: "", itemCount: 0, byteCount: 0)
        }
        return .empty
    }

    static func materialize(
        from pasteboard: NSPasteboard = .general,
        into directory: URL = cacheDirectory()
    ) throws -> [LocalFileItem] {
        try materialize(payload(from: pasteboard), into: directory)
    }

    static func materialize(_ payload: ClipboardPayload, into directory: URL) throws -> [LocalFileItem] {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let files = existingFiles(payload.fileURLs)
        if !files.isEmpty {
            return try FileOps.collectItems(from: files).filter { !$0.isDirectory }
        }

        let stamp = timestamp()
        if let pdf = payload.pdfData, !pdf.isEmpty {
            let url = directory.appendingPathComponent("Clipboard-\(stamp).pdf")
            try pdf.write(to: url, options: .atomic)
            return [item(for: url)]
        }

        if let image = payload.imageData, !image.isEmpty {
            let ext = payload.imageFileExtension.isEmpty ? "png" : payload.imageFileExtension
            let url = directory.appendingPathComponent("Clipboard-\(stamp).\(ext)")
            try image.write(to: url, options: .atomic)
            return [item(for: url)]
        }

        if let text = usableText(payload.text) {
            let url = directory.appendingPathComponent("Clipboard-\(stamp).txt")
            try text.write(to: url, atomically: true, encoding: .utf8)
            return [item(for: url)]
        }

        if payload.hasItems {
            throw OsbridgeError.unsupportedClipboard
        }
        throw OsbridgeError.emptyClipboard
    }

    static func payload(from pasteboard: NSPasteboard) -> ClipboardPayload {
        var payload = ClipboardPayload()
        payload.fileURLs = fileURLs(from: pasteboard)
        payload.pdfData = pasteboard.data(forType: .pdf)
        if let image = imagePayload(from: pasteboard) {
            payload.imageData = image.data
            payload.imageFileExtension = image.fileExtension
            payload.imagePreview = image.preview
        }
        payload.text = plainText(from: pasteboard)
        payload.hasItems = pasteboard.pasteboardItems?.isEmpty == false
        return payload
    }

    static func cacheDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Osbridge/Clipboard", isDirectory: true)
    }

    static func fileURLs(from pasteboard: NSPasteboard) -> [URL] {
        var urls: [URL] = []
        if let objects = pasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL] {
            urls.append(contentsOf: objects)
        }
        if urls.isEmpty,
           let paths = pasteboard.propertyList(forType: NSPasteboard.PasteboardType("NSFilenamesPboardType")) as? [String] {
            urls.append(contentsOf: paths.map { URL(fileURLWithPath: $0) })
        }
        return existingFiles(urls)
    }

    private static func existingFiles(_ urls: [URL]) -> [URL] {
        var seen = Set<String>()
        return urls.filter { url in
            let path = url.standardizedFileURL.path
            guard FileManager.default.fileExists(atPath: path), seen.insert(path).inserted else {
                return false
            }
            return true
        }
    }

    private static func usableText(_ text: String?) -> String? {
        guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return text
    }

    private static func plainText(from pasteboard: NSPasteboard) -> String? {
        if let text = usableText(pasteboard.string(forType: .string)) {
            return text
        }
        if let rtf = pasteboard.data(forType: .rtf),
           let attributed = NSAttributedString(rtf: rtf, documentAttributes: nil) {
            return usableText(attributed.string)
        }
        return nil
    }

    private static func imagePayload(from pasteboard: NSPasteboard) -> (data: Data, fileExtension: String, preview: String)? {
        if let png = pasteboard.data(forType: .png), !png.isEmpty {
            return (png, "png", imagePreview(from: png) ?? "PNG")
        }
        if let jpeg = pasteboard.data(forType: NSPasteboard.PasteboardType("public.jpeg")), !jpeg.isEmpty {
            return (jpeg, "jpg", imagePreview(from: jpeg) ?? "JPEG")
        }
        if let image = NSImage(pasteboard: pasteboard), let png = pngData(from: image) {
            let size = image.size
            let preview = size.width > 0 && size.height > 0
                ? "\(Int(size.width.rounded())) × \(Int(size.height.rounded()))"
                : "PNG"
            return (png, "png", preview)
        }
        if let tiff = pasteboard.data(forType: .tiff), !tiff.isEmpty,
           let image = NSImage(data: tiff), let png = pngData(from: image) {
            return (png, "png", imagePreview(from: png) ?? "PNG")
        }
        return nil
    }

    static func pngData(from image: NSImage) -> Data? {
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
        return bitmap.representation(using: .png, properties: [:])
    }

    private static func imagePreview(from data: Data) -> String? {
        guard let image = NSImage(data: data) else { return nil }
        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }
        return "\(Int(size.width.rounded())) × \(Int(size.height.rounded()))"
    }

    private static func item(for url: URL) -> LocalFileItem {
        LocalFileItem(
            url: url,
            relativePath: url.lastPathComponent,
            size: fileSize(at: url),
            isDirectory: false
        )
    }

    private static func fileSize(at url: URL) -> Int64 {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else { return 0 }
        if isDirectory.boolValue {
            return (try? FileOps.collectItems(from: [url]).filter { !$0.isDirectory }.reduce(0) { $0 + $1.size }) ?? 0
        }
        return (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
    }

    private static func timestamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: Date())
    }
}
