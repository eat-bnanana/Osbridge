import SwiftUI

struct OverviewView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                statusBanner
                if model.needsLocalNetworkPermission || model.localNetworkPermission == .requesting {
                    LocalNetworkPermissionCard()
                }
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
            Text(model.networkStatus.title)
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
            } else if model.networkStatus == .permissionDenied {
                Text(model.l10n.localNetworkPermissionDenied)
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
        case .offline, .discoveryFailed, .permissionDenied: return Theme.warning
        }
    }

    private var readyCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 10) {
                Text(model.l10n.heroTitle)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                Text(model.isListening ? model.l10n.listening : model.statusMessage)
                    .font(.system(size: 13))
                    .foregroundStyle(.white)
                Text(model.l10n.localAddress(ip: LocalNetwork.primaryIPv4(), port: model.listenPort))
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.92))
                HStack(spacing: 8) {
                    Button(model.l10n.sendFiles) {
                        model.sidebar = .send
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color.white, in: Capsule())

                    Button(model.l10n.enterChatRoom) {
                        model.openChatRoom()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color.white.opacity(0.18), in: Capsule())
                }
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
            Text(model.l10n.nearbyDevices)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            if model.needsLocalNetworkPermission {
                Text(model.l10n.localNetworkPermissionDeniedHint)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .osCard()
            } else if model.devices.isEmpty {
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
                Text(model.l10n.recentTransfers)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Button(model.l10n.viewAll) { model.sidebar = .history }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.accentDark)
                    .font(.system(size: 13, weight: .medium))
            }
            if model.recentTransfers.isEmpty {
                Text(model.l10n.noTransfersYet)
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

struct LocalNetworkPermissionCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: "lock.laptopcomputer")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Theme.warning)
                .frame(width: 44, height: 44)
                .background(Theme.warning.opacity(0.12), in: RoundedRectangle(cornerRadius: 13, style: .continuous))

            VStack(alignment: .leading, spacing: 8) {
                Text(model.l10n.localNetworkPermissionTitle)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(model.localNetworkPermission == .denied ? model.l10n.localNetworkPermissionDeniedHint : model.l10n.localNetworkPermissionHint)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Button(model.isRequestingLocalNetworkPermission ? model.l10n.requestingLocalNetworkPermission : model.l10n.requestLocalNetworkPermissionAgain) {
                        model.requestLocalNetworkPermission()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(model.isRequestingLocalNetworkPermission)

                    Button(model.l10n.openLocalNetworkSettings) {
                        model.openLocalNetworkSettings()
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .osCard()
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
                Text(model.l10n.lookingForDevices)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(model.l10n.lookingForDevicesHint)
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
                    Text(model.isDiscovering ? model.l10n.scanning : model.l10n.disconnected)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
                Button(model.l10n.scanAgain) {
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
                    Text(device.isOnline ? model.l10n.online : model.l10n.offline)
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
        .accessibilityLabel(model.l10n.deviceAccessibility(name: device.name, platform: device.platform.displayName, online: device.isOnline))
    }
}
