import SwiftUI

struct OverviewView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                statusBanner
                readyCard
                devicesSection
                recentSection
            }
            .padding(28)
        }
        .background(Color.clear)
    }

    private var statusBanner: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)
            Text(model.networkStatus.rawValue)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Spacer()
            if model.networkStatus == .offline {
                Text(CopyText.noNetwork)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
            } else if model.networkStatus == .discoveryFailed {
                Text(CopyText.firewall)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(14)
        .osCard()
    }

    private var statusColor: Color {
        switch model.networkStatus {
        case .connected: return Theme.success
        case .scanning: return Theme.accent
        case .offline, .discoveryFailed: return Theme.warning
        }
    }

    private var readyCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 10) {
                Text("文件，直接抵达。")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                Text(model.isListening ? "Osbridge 正在局域网内监听" : model.statusMessage)
                    .font(.system(size: 13))
                    .foregroundStyle(.white)
                Text("本机地址 \(LocalNetwork.primaryIPv4())  ·  端口 \(model.listenPort)")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.92))
                Button("发送文件") {
                    model.sidebar = .send
                }
                .buttonStyle(.plain)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Color.white, in: Capsule())
            }
            Spacer()
            NetworkOrbitArt()
        }
        .padding(22)
        .background(
            LinearGradient(
                colors: [Color(red: 0.10, green: 0.50, blue: 0.96), Color(red: 0.04, green: 0.30, blue: 0.70)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusLarge, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.radiusLarge, style: .continuous)
                .stroke(Color.white.opacity(0.28), lineWidth: 1)
        }
        .shadow(color: Theme.accent.opacity(0.24), radius: 20, y: 10)
    }

    private var devicesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("附近设备")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            if model.devices.isEmpty {
                NearbyDevicesEmptyState()
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                    ForEach(model.devices) { device in
                        DeviceCard(device: device)
                            .transition(.opacity)
                    }
                }
                .animation(.easeInOut(duration: 0.18), value: model.devices)
            }
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("最近传输")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Button("查看全部") { model.sidebar = .history }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.accentDark)
                    .font(.system(size: 13, weight: .medium))
            }
            if model.recentTransfers.isEmpty {
                Text("还没有传输记录")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .osCard()
            } else {
                VStack(spacing: 8) {
                    ForEach(model.recentTransfers) { record in
                        TransferRow(record: record, compact: true)
                    }
                }
            }
        }
    }
}

private struct NearbyDevicesEmptyState: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(Theme.accent.opacity(0.12))
                    .frame(width: 58, height: 58)
                Circle()
                    .stroke(Theme.accent.opacity(0.24), lineWidth: 1)
                    .frame(width: 44, height: 44)
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("正在寻找附近设备")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text("请确认其他电脑已打开 Osbridge，并连接到同一局域网。")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 12)

            VStack(alignment: .trailing, spacing: 8) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(model.isDiscovering ? Theme.success : Theme.warning)
                        .frame(width: 7, height: 7)
                    Text(model.isDiscovering ? "扫描中" : "未连接")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
                Button("重新扫描") {
                    model.stopServices()
                    model.startServices()
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .osCard()
    }
}

struct DeviceCard: View {
    @Environment(AppModel.self) private var model
    let device: PeerDevice
    var selectable = false

    var body: some View {
        Button {
            model.selectedDeviceId = device.id
            model.sidebar = .send
            model.sendStep = 2
        } label: {
            HStack(spacing: 12) {
                Image(systemName: device.platform.symbol)
                    .font(.system(size: 20))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 40, height: 40)
                    .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(device.name)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("\(device.platform.displayName) · \(device.host)")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                    Text(device.isOnline ? "在线" : "离线")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(device.isOnline ? Theme.success : Theme.warning)
                }
                Spacer()
                if selectable, model.selectedDeviceId == device.id {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Theme.accent)
                }
            }
            .padding(14)
            .osCard()
            .opacity(device.isOnline ? 1 : 0.7)
        }
        .buttonStyle(.plain)
        .disabled(!device.isOnline)
        .accessibilityLabel("\(device.name)，\(device.platform.displayName)，\(device.isOnline ? "在线" : "离线")")
    }
}
