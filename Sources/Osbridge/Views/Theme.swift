import AppKit
import SwiftUI

enum Theme {
    static let background = adaptive(
        light: NSColor(calibratedRed: 0.925, green: 0.944, blue: 0.972, alpha: 1),
        dark: NSColor(calibratedRed: 0.055, green: 0.075, blue: 0.115, alpha: 1)
    )
    static let card = adaptive(
        light: NSColor(calibratedWhite: 1.0, alpha: 0.68),
        dark: NSColor(calibratedRed: 0.12, green: 0.16, blue: 0.23, alpha: 0.72)
    )
    static let sidebar = adaptive(
        light: NSColor(calibratedWhite: 1.0, alpha: 0.54),
        dark: NSColor(calibratedRed: 0.08, green: 0.11, blue: 0.17, alpha: 0.72)
    )
    static let textPrimary = adaptive(
        light: NSColor(calibratedRed: 0.125, green: 0.129, blue: 0.149, alpha: 1),
        dark: NSColor(calibratedRed: 0.945, green: 0.945, blue: 0.957, alpha: 1)
    )
    static let textSecondary = adaptive(
        light: NSColor(calibratedRed: 0.345, green: 0.353, blue: 0.400, alpha: 1),
        dark: NSColor(calibratedRed: 0.710, green: 0.718, blue: 0.760, alpha: 1)
    )
    static let line = adaptive(
        light: NSColor(calibratedRed: 0.73, green: 0.79, blue: 0.88, alpha: 0.72),
        dark: NSColor(calibratedRed: 0.34, green: 0.42, blue: 0.56, alpha: 0.8)
    )
    static let accent = Color(red: 0.08, green: 0.48, blue: 0.95)
    static let accentDark = adaptive(
        light: NSColor(calibratedRed: 0.03, green: 0.30, blue: 0.72, alpha: 1),
        dark: NSColor(calibratedRed: 0.42, green: 0.72, blue: 1.0, alpha: 1)
    )
    static let accentSoft = adaptive(
        light: NSColor(calibratedRed: 0.84, green: 0.92, blue: 1.0, alpha: 0.82),
        dark: NSColor(calibratedRed: 0.10, green: 0.28, blue: 0.48, alpha: 0.72)
    )
    static let success = Color(red: 0.184, green: 0.710, blue: 0.455)
    static let warning = Color(red: 0.780, green: 0.510, blue: 0.090)
    static let danger = Color(red: 0.780, green: 0.255, blue: 0.310)
    static let glassHighlight = adaptive(
        light: NSColor(calibratedWhite: 1.0, alpha: 0.62),
        dark: NSColor(calibratedWhite: 1.0, alpha: 0.16)
    )
    static let glassDivider = adaptive(
        light: NSColor(calibratedWhite: 1.0, alpha: 0.48),
        dark: NSColor(calibratedWhite: 1.0, alpha: 0.12)
    )
    static let radiusSmall: CGFloat = 8
    static let radiusMedium: CGFloat = 12
    static let radiusLarge: CGFloat = 15
    static let radiusXL: CGFloat = 22

    /// Layered color used behind the translucent surfaces. Keeping this in one
    /// place makes the interface feel cohesive while allowing the material to
    /// adapt naturally to light and dark mode.
    static var ambientBackground: some View {
        ZStack {
            Theme.background
            LinearGradient(
                colors: [
                    Color.white.opacity(0.44),
                    Color(red: 0.70, green: 0.84, blue: 1.0).opacity(0.22)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(Color(red: 0.15, green: 0.55, blue: 1.0).opacity(0.18))
                .frame(width: 420, height: 420)
                .blur(radius: 70)
                .offset(x: 380, y: -260)
            Circle()
                .fill(Color(red: 0.15, green: 0.82, blue: 0.78).opacity(0.12))
                .frame(width: 360, height: 360)
                .blur(radius: 80)
                .offset(x: -360, y: 280)
        }
        .ignoresSafeArea()
    }

    private static func adaptive(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil, dynamicProvider: { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        }))
    }
}

enum ResourceImage {
    static func nsImage(_ name: String) -> NSImage? {
        if let url = Bundle.module.url(forResource: name, withExtension: "png") {
            return NSImage(contentsOf: url)
        }
        if let url = Bundle.main.url(forResource: name, withExtension: "png") {
            return NSImage(contentsOf: url)
        }
        return nil
    }

    static func image(_ name: String) -> Image {
        if let nsImage = nsImage(name) {
            return Image(nsImage: nsImage)
        }
        return Image(systemName: "photo")
    }
}

struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .foregroundStyle(Theme.textPrimary)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: Theme.radiusLarge, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radiusLarge, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [Theme.glassHighlight, Theme.line.opacity(0.58)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(color: Theme.accent.opacity(0.07), radius: 18, y: 8)
    }
}

struct GlassPanel<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        content
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: Theme.radiusXL, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.radiusXL, style: .continuous)
                    .stroke(Theme.glassHighlight, lineWidth: 1)
            }
            .shadow(color: Color.black.opacity(0.10), radius: 24, y: 10)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                LinearGradient(
                    colors: [Theme.accent.opacity(configuration.isPressed ? 0.82 : 1), Color(red: 0.02, green: 0.30, blue: 0.72).opacity(configuration.isPressed ? 0.82 : 1)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .opacity(isEnabled ? 1 : 0.45),
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.white.opacity(0.24), lineWidth: 1)
            }
            .shadow(color: Theme.accent.opacity(isEnabled ? 0.22 : 0), radius: 10, y: 4)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Theme.textPrimary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(configuration.isPressed ? Theme.accentSoft : Theme.card, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Theme.line, lineWidth: 1)
            )
    }
}

extension View {
    func osCard() -> some View {
        modifier(CardBackground())
    }

    func glassPanel() -> some View {
        GlassPanel { self }
    }
}
