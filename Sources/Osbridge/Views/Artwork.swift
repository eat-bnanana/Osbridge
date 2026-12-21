import SwiftUI

struct OsbridgeMarkView: View {
    var size: CGFloat = 28

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.23, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.553, green: 0.502, blue: 0.945), Color(red: 0.318, green: 0.263, blue: 0.769)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            HStack(alignment: .bottom, spacing: size * 0.08) {
                Capsule().fill(.white.opacity(0.62)).frame(width: size * 0.11, height: size * 0.27)
                Capsule().fill(.white.opacity(0.82)).frame(width: size * 0.11, height: size * 0.39)
                Capsule().fill(.white).frame(width: size * 0.11, height: size * 0.51)
            }
        }
        .frame(width: size, height: size)
    }
}

struct EmptyDevicesArt: View {
    var body: some View {
        Canvas { context, size in
            let midY = size.height * 0.42
            var dash = Path()
            dash.move(to: CGPoint(x: size.width * 0.28, y: midY))
            dash.addLine(to: CGPoint(x: size.width * 0.72, y: midY))
            context.stroke(dash, with: .color(Color(red: 0.784, green: 0.765, blue: 0.949)), style: StrokeStyle(lineWidth: 2, dash: [5, 7]))

            drawMonitor(context: context, origin: CGPoint(x: size.width * 0.12, y: size.height * 0.18), fill: Color(red: 0.953, green: 0.945, blue: 1), stroke: Color(red: 0.741, green: 0.714, blue: 0.957))
            drawMonitor(context: context, origin: CGPoint(x: size.width * 0.66, y: size.height * 0.18), fill: Color(red: 0.933, green: 0.961, blue: 1), stroke: Color(red: 0.718, green: 0.796, blue: 0.937))

            context.fill(Path(ellipseIn: CGRect(x: size.width * 0.5 - 7, y: midY - 7, width: 14, height: 14)), with: .color(Theme.accentSoft))
            context.stroke(Path(ellipseIn: CGRect(x: size.width * 0.5 - 7, y: midY - 7, width: 14, height: 14)), with: .color(Theme.accent), lineWidth: 2)

        }
        .frame(height: 160)
    }

    private func drawMonitor(context: GraphicsContext, origin: CGPoint, fill: Color, stroke: Color) {
        let rect = CGRect(x: origin.x, y: origin.y, width: 88, height: 58)
        context.fill(Path(roundedRect: rect, cornerRadius: 10), with: .color(fill))
        context.stroke(Path(roundedRect: rect, cornerRadius: 10), with: .color(stroke), lineWidth: 2)
        context.fill(Path(roundedRect: CGRect(x: origin.x + 17, y: origin.y + 17, width: 54, height: 29), cornerRadius: 5), with: .color(.white))
    }
}

struct FileTransferArt: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color(red: 0.973, green: 0.969, blue: 1.0))
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color(red: 0.647, green: 0.616, blue: 0.910), lineWidth: 2))
                .frame(width: 99, height: 130)
            VStack(alignment: .leading, spacing: 10) {
                Capsule().fill(Color(red: 0.725, green: 0.698, blue: 0.945)).frame(width: 55, height: 5)
                Capsule().fill(Color(red: 0.725, green: 0.698, blue: 0.945)).frame(width: 55, height: 5)
                Capsule().fill(Color(red: 0.725, green: 0.698, blue: 0.945)).frame(width: 38, height: 5)
            }
            Circle()
                .fill(Theme.accent.opacity(0.12))
                .frame(width: 74, height: 74)
                .offset(x: 46, y: 28)
            Image(systemName: "arrow.right")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .offset(x: 46, y: 28)
            Circle()
                .fill(Theme.success)
                .frame(width: 14, height: 14)
                .overlay(Circle().stroke(.white, lineWidth: 3))
                .offset(x: 58, y: -52)
        }
        .frame(width: 180, height: 150)
    }
}

struct NetworkOrbitArt: View {
    var body: some View {
        ZStack {
            Ellipse()
                .stroke(.white.opacity(0.28), lineWidth: 2)
                .frame(width: 280, height: 120)
                .rotationEffect(.degrees(-20))
            Ellipse()
                .stroke(.white.opacity(0.2), lineWidth: 2)
                .frame(width: 220, height: 160)
                .rotationEffect(.degrees(32))
            Circle()
                .fill(.white.opacity(0.16))
                .overlay(Circle().stroke(.white.opacity(0.55), lineWidth: 2))
                .frame(width: 72, height: 72)
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: 300, height: 180)
    }
}

struct ConnectedStatusArt: View {
    var online: Bool

    var body: some View {
        ZStack {
            Circle().stroke(Theme.accent.opacity(0.12), lineWidth: 2).frame(width: 54, height: 54)
            Circle().stroke(Theme.accent.opacity(0.2), style: StrokeStyle(lineWidth: 2, dash: [4, 5])).frame(width: 38, height: 38)
            Circle().fill(Theme.accentSoft).overlay(Circle().stroke(Theme.accent, lineWidth: 2)).frame(width: 22, height: 22)
            Circle()
                .fill(online ? Theme.success : Theme.warning)
                .frame(width: 10, height: 10)
                .overlay(Circle().stroke(.white, lineWidth: 2))
                .offset(y: -28)
        }
        .frame(width: 64, height: 64)
    }
}
