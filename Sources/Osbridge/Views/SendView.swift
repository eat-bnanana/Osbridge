import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct SendView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                stepHeader
                HStack(alignment: .top, spacing: 16) {
                    devicePicker
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                    filePicker
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                clipboardCard
                sendBar
            }
            .padding(28)
        }
        .background(Color.clear)
        .foregroundStyle(Theme.textPrimary)
        .onAppear {
            model.refreshClipboard()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refreshClipboardIfNeeded()
        }
    }

    private var stepHeader: some View {
        HStack(spacing: 10) {
            stepChip(1, model.l10n.chooseDevice, active: true)
            Image(systemName: "chevron.right")
                .foregroundStyle(Theme.textSecondary)
            stepChip(2, model.l10n.addFiles, active: model.selectedDevice != nil)
            Spacer()
            if let device = model.selectedDevice {
                Text(model.l10n.sendTo(device.name))
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
            } else if model.selectedDeviceRecord?.isOnline == false {
                Text(model.l10n.deviceIsOffline)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.warning)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.26), lineWidth: 1))
    }

    private func stepChip(_ index: Int, _ title: String, active: Bool) -> some View {
        HStack(spacing: 6) {
            Text("\(index)")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(active ? Color.white : Theme.textPrimary)
                .frame(width: 18, height: 18)
                .background(active ? Theme.accent : Theme.line, in: Circle())
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(active ? Theme.textPrimary : Theme.textSecondary)
        }
    }

    private var devicePicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            panelHeader(step: "01", title: model.l10n.destinationDevice, subtitle: model.l10n.destinationHint)
            if model.needsLocalNetworkPermission || model.localNetworkPermission == .requesting {
                LocalNetworkPermissionCard()
            } else if model.onlineDevices.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Image(systemName: "network")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 44, height: 44)
                        .background(Theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    Text(model.l10n.lookingForDevicesShort)
                        .font(.system(size: 15, weight: .semibold))
                    Text(model.l10n.lookingForDevicesSendHint)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 7) {
                        Circle().fill(model.isDiscovering ? Theme.success : Theme.warning).frame(width: 7, height: 7)
                        Text(model.isDiscovering ? model.l10n.autoScanning : model.l10n.waitingForNetwork)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(18)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.line.opacity(0.6), lineWidth: 1))
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                    ForEach(model.onlineDevices) { device in
                        DeviceCard(device: device, selectable: true)
                    }
                }
            }
            if model.selectedDeviceRecord?.isOnline == false {
                Text(CopyText.deviceOffline)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.warning)
            }
        }
        .padding(16)
        .osCard()
    }

    private var filePicker: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                panelHeader(step: "02", title: model.l10n.addFiles, subtitle: model.l10n.addFilesHint)
                Spacer()
                Button {
                    model.chooseFiles()
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityLabel(model.l10n.chooseFilesAccessibility)
            }

            VStack(spacing: 12) {
                Image(systemName: model.isDropTargeted ? "arrow.down.doc.fill" : "arrow.down.doc")
                    .font(.system(size: 28, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .padding(.bottom, 2)
                Text(model.isDropTargeted ? model.l10n.dropToAdd : model.l10n.dragFilesHere)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(model.l10n.dropHint)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
                Text(model.l10n.fileSizeLimitHint)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            }
            .frame(maxWidth: .infinity, minHeight: 150)
            .background(model.isDropTargeted ? Theme.accentSoft : Theme.card)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radiusLarge, style: .continuous)
                    .stroke(model.isDropTargeted ? Theme.accent : Theme.line, style: StrokeStyle(lineWidth: model.isDropTargeted ? 2 : 1, dash: [7, 6]))
            )
            .clipShape(RoundedRectangle(cornerRadius: Theme.radiusLarge, style: .continuous))
            .onDrop(of: [UTType.fileURL], isTargeted: Binding(
                get: { model.isDropTargeted },
                set: { model.isDropTargeted = $0 }
            )) { providers in
                DropLoader.load(providers) { urls in
                    model.addFiles(urls)
                }
                return true
            }
            .onTapGesture {
                model.chooseFiles()
            }

            if !model.pendingFiles.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(model.pendingFiles) { item in
                        HStack {
                            Image(systemName: fileSymbol(for: item.url))
                                .foregroundStyle(Theme.accent)
                            Text(item.url.lastPathComponent)
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            Spacer()
                            Text(FileOps.formatBytes(item.size))
                                .foregroundStyle(Theme.textSecondary)
                            Button {
                                model.removePending(item)
                            } label: {
                                Image(systemName: "xmark")
                                    .foregroundStyle(Theme.textSecondary)
                            }
                            .buttonStyle(.plain)
                            .disabled(model.sendPhase == .sending)
                        }
                        .font(.system(size: 13))
                        .padding(10)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(Theme.line, lineWidth: 1)
                        )
                    }
                    Text(model.l10n.pendingFilesSummary(count: model.pendingFiles.count, size: FileOps.formatBytes(model.pendingTotalBytes)))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                    if model.shouldRecommendArchive {
                        Text(model.l10n.archiveRecommendedHint)
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.warning)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            ForEach(model.activeTransfers.filter { $0.direction == .sending }) { record in
                TransferRow(record: record, compact: true)
            }
        }
        .padding(16)
        .osCard()
    }

    private func panelHeader(step: String, title: String, subtitle: String) -> some View {
        HStack(spacing: 10) {
            Text(step)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Theme.accent, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }

    private var clipboardCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                HStack(spacing: 10) {
                    Image(systemName: clipboardSymbol)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 32, height: 32)
                        .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.l10n.clipboardSection)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                        Text(model.l10n.clipboardHint)
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                Spacer()
                Button(model.l10n.refreshClipboard) {
                    model.refreshClipboard()
                }
                .buttonStyle(SecondaryButtonStyle())
            }

            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(model.l10n.clipboardKindTitle(model.clipboardSnapshot.kind))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(clipboardDetail)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 12)
                Button(model.l10n.sendClipboard) {
                    model.sendClipboard()
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!model.canSendClipboard)
            }
            .padding(14)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Theme.line.opacity(0.7), lineWidth: 1)
            )
        }
        .padding(16)
        .osCard()
    }

    private var clipboardSymbol: String {
        switch model.clipboardSnapshot.kind {
        case .text: return "doc.plaintext"
        case .image: return "photo"
        case .pdf: return "doc.richtext"
        case .files: return "doc.on.doc"
        case .empty, .unsupported: return "clipboard"
        }
    }

    private var clipboardDetail: String {
        let snapshot = model.clipboardSnapshot
        switch snapshot.kind {
        case .empty:
            return model.l10n.clipboardEmptyHint
        case .unsupported:
            return model.l10n.clipboardUnsupportedHint
        case .files:
            return model.l10n.clipboardFilesSummary(count: snapshot.itemCount, size: FileOps.formatBytes(snapshot.byteCount))
                + (snapshot.preview.isEmpty ? "" : " · \(snapshot.preview)")
        case .text, .image, .pdf:
            if snapshot.preview.isEmpty {
                return FileOps.formatBytes(snapshot.byteCount)
            }
            return "\(snapshot.preview) · \(FileOps.formatBytes(snapshot.byteCount))"
        }
    }

    private var sendBar: some View {
        HStack {
            if let device = model.selectedDevice {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Theme.success)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.l10n.readyToSend)
                        .font(.system(size: 13, weight: .semibold))
                    Text(model.l10n.willSend(to: device.name, count: model.pendingFiles.count))
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                }
            } else {
                Image(systemName: "info.circle")
                    .foregroundStyle(Theme.textSecondary)
                Text(model.l10n.chooseDeviceToSend)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            if model.sendPhase == .sending {
                if model.isWaitingForAccept {
                    Text(model.l10n.waitingForAcceptHint)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                }
                Button(model.l10n.cancelSending) {
                    model.cancelSend()
                }
                .buttonStyle(SecondaryButtonStyle())
            } else {
                Button(model.sendButtonTitle) {
                    model.sendPending()
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!model.canSend)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .osCard()
    }

    private func fileSymbol(for url: URL) -> String {
        switch url.pathExtension.lowercased() {
        case "png", "jpg", "jpeg", "gif", "heic", "webp": return "photo"
        case "mp4", "mov", "mkv": return "film"
        case "mp3", "wav", "aac": return "music.note"
        case "zip", "rar", "7z": return "archivebox"
        case "pdf": return "doc.richtext"
        default: return "doc"
        }
    }
}
