import Foundation

struct AppRelease: Equatable, Sendable {
    var version: String
    var tagName: String
    var pageURL: URL
    var downloadURL: URL?
    var notes: String?
}

enum UpdateCheckError: LocalizedError, Equatable {
    case invalidResponse
    case http(Int)
    case decoding

    var errorDescription: String? {
        CopyText.updateCheckFailed
    }
}

enum AppVersion {
    static func normalize(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.lowercased().hasPrefix("v") {
            value.removeFirst()
        }
        return value
    }

    static func compare(_ lhs: String, _ rhs: String) -> ComparisonResult {
        let left = numericComponents(lhs)
        let right = numericComponents(rhs)
        let count = max(left.count, right.count)
        for index in 0..<count {
            let leftValue = index < left.count ? left[index] : 0
            let rightValue = index < right.count ? right[index] : 0
            if leftValue < rightValue { return .orderedAscending }
            if leftValue > rightValue { return .orderedDescending }
        }
        return .orderedSame
    }

    static func isNewer(_ candidate: String, than current: String) -> Bool {
        compare(candidate, current) == .orderedDescending
    }

    private static func numericComponents(_ raw: String) -> [Int] {
        normalize(raw).split(separator: ".").map { part in
            Int(part.prefix(while: \.isNumber)) ?? 0
        }
    }
}

enum UpdateChecker {
    static let latestReleaseURL = URL(string: "https://api.github.com/repos/eat-bnanana/Osbridge/releases/latest")!
    static let releasesPageURL = URL(string: "https://github.com/eat-bnanana/Osbridge/releases/latest")!

    static func fetchLatestRelease(session: URLSession = .shared) async throws -> AppRelease {
        var request = URLRequest(url: latestReleaseURL)
        request.setValue("Osbridge/\(OsbridgeProtocol.appVersion)", forHTTPHeaderField: "User-Agent")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 12

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw UpdateCheckError.invalidResponse
        }

        guard let http = response as? HTTPURLResponse else {
            throw UpdateCheckError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            throw UpdateCheckError.http(http.statusCode)
        }
        return try parse(data)
    }

    static func parse(_ data: Data) throws -> AppRelease {
        let decoded: GitHubRelease
        do {
            decoded = try JSONDecoder().decode(GitHubRelease.self, from: data)
        } catch {
            throw UpdateCheckError.decoding
        }

        let version = AppVersion.normalize(decoded.tagName)
        guard !version.isEmpty, let pageURL = URL(string: decoded.htmlURL) else {
            throw UpdateCheckError.decoding
        }

        let downloadURL = decoded.assets
            .first(where: { asset in
                let name = asset.name.lowercased()
                return name.contains("macos") && name.hasSuffix(".zip")
            })
            .flatMap { URL(string: $0.browserDownloadURL) }

        let notes = decoded.body?.trimmingCharacters(in: .whitespacesAndNewlines)
        return AppRelease(
            version: version,
            tagName: decoded.tagName,
            pageURL: pageURL,
            downloadURL: downloadURL,
            notes: (notes?.isEmpty == false) ? notes : nil
        )
    }
}

private struct GitHubRelease: Decodable {
    var tagName: String
    var htmlURL: String
    var body: String?
    var assets: [GitHubAsset]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case htmlURL = "html_url"
        case body
        case assets
    }
}

private struct GitHubAsset: Decodable {
    var name: String
    var browserDownloadURL: String

    enum CodingKeys: String, CodingKey {
        case name
        case browserDownloadURL = "browser_download_url"
    }
}
