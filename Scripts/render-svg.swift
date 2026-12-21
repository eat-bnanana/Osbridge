import AppKit
import Foundation
import WebKit

final class Renderer: NSObject, WKNavigationDelegate {
    let webView: WKWebView
    var continuation: CheckedContinuation<NSImage, Error>?

    override init() {
        let config = WKWebViewConfiguration()
        webView = WKWebView(frame: .zero, configuration: config)
        super.init()
        webView.navigationDelegate = self
        webView.setValue(false, forKey: "drawsBackground")
    }

    func render(svgURL: URL, width: Int, height: Int) async throws -> NSImage {
        webView.frame = NSRect(x: 0, y: 0, width: width, height: height)
        let svg = try String(contentsOf: svgURL, encoding: .utf8)
        let html = """
        <html>
        <head>
        <meta charset="utf-8">
        <style>
          html, body { margin: 0; padding: 0; background: transparent; width: \(width)px; height: \(height)px; overflow: hidden; }
          svg { width: \(width)px; height: \(height)px; display: block; }
        </style>
        </head>
        <body>\(svg)</body>
        </html>
        """
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            webView.loadHTMLString(html, baseURL: svgURL.deletingLastPathComponent())
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            let config = WKSnapshotConfiguration()
            config.rect = webView.bounds
            webView.takeSnapshot(with: config) { image, error in
                if let error {
                    self.continuation?.resume(throwing: error)
                } else if let image {
                    self.continuation?.resume(returning: image)
                } else {
                    self.continuation?.resume(throwing: NSError(domain: "render", code: 1))
                }
                self.continuation = nil
            }
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        continuation?.resume(throwing: error)
        continuation = nil
    }
}

func writePNG(_ image: NSImage, to url: URL) throws {
    guard let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "render", code: 2)
    }
    try png.write(to: url)
}

let args = CommandLine.arguments
guard args.count >= 5,
      let width = Int(args[3]),
      let height = Int(args[4]) else {
    fputs("usage: render-svg.swift input.svg output.png width height\n", stderr)
    exit(1)
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)

let renderer = Renderer()
let semaphore = DispatchSemaphore(value: 0)
var exitCode: Int32 = 0

Task { @MainActor in
    do {
        let image = try await renderer.render(
            svgURL: URL(fileURLWithPath: args[1]),
            width: width,
            height: height
        )
        try writePNG(image, to: URL(fileURLWithPath: args[2]))
        print("wrote \(args[2])")
    } catch {
        fputs("render failed: \(error)\n", stderr)
        exitCode = 1
    }
    semaphore.signal()
}

DispatchQueue.global().async {
    semaphore.wait()
    exit(exitCode)
}

app.run()
