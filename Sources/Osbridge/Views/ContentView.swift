import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 0) {
            SidebarView()
                .frame(width: 224)
            VStack(spacing: 0) {
                HeaderBar()
                if let record = model.lastReceivedRecord {
                    ReceivedFileBanner(record: record)
                }
                if let summary = model.lastSentSummary {
                    SentFileBanner(summary: summary)
                }
                Group {
                    switch model.sidebar {
                    case .overview: OverviewView()
                    case .send: SendView()
                    case .chat: ChatView()
                    case .history: HistoryView()
                    case .settings: SettingsView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background { Theme.ambientBackground }
        }
        .background { Theme.ambientBackground }
        .foregroundStyle(Theme.textPrimary)
        .tint(Theme.accent)
        .environment(\.resolvedLanguage, model.resolvedLanguage)
        .environment(\.locale, model.l10n.locale)
        .id(model.resolvedLanguage)
        .animation(.easeInOut(duration: 0.2), value: model.sidebar)
        .onDrop(of: [UTType.fileURL], isTargeted: Binding(
            get: { model.isDropTargeted },
            set: { model.isDropTargeted = $0 }
        )) { providers in
            DropLoader.load(providers) { urls in
                model.addFiles(urls)
                model.sidebar = .send
            }
            return true
        }
        .sheet(isPresented: Binding(
            get: { model.showHelp },
            set: { model.showHelp = $0 }
        )) {
            HelpView()
                .environment(model)
        }
        .sheet(item: Binding(
            get: { model.incomingRequest },
            set: { if $0 == nil { model.resolveIncoming(.reject) } }
        )) { request in
            ReceiveConfirmView(request: request)
                .environment(model)
        }
        .alert(model.l10n.notice, isPresented: Binding(
            get: { model.presentedNotice != nil },
            set: { if !$0 { model.clearNotice() } }
        )) {
            Button(model.l10n.ok, role: .cancel) { model.clearNotice() }
        } message: {
            Text(model.presentedNotice ?? "")
        }
        .alert(model.l10n.deleteLocalFile, isPresented: Binding(
            get: { model.pendingDeleteLocalFile != nil },
            set: { if !$0 { model.pendingDeleteLocalFile = nil } }
        )) {
            Button(model.l10n.cancel, role: .cancel) { model.pendingDeleteLocalFile = nil }
            Button(model.l10n.deleteFile, role: .destructive) { model.confirmDeleteLocalFile() }
        } message: {
            Text(model.l10n.deleteLocalFileMessage)
        }
        .alert(model.l10n.clearHistoryTitle, isPresented: Binding(
            get: { model.showClearHistoryConfirm },
            set: { model.showClearHistoryConfirm = $0 }
        )) {
            Button(model.l10n.cancel, role: .cancel) { model.showClearHistoryConfirm = false }
            Button(model.l10n.clear, role: .destructive) { model.clearHistory() }
        } message: {
            Text(model.l10n.clearHistoryMessage)
        }
    }
}

struct ReceivedFileBanner: View {
    @Environment(AppModel.self) private var model
    let record: TransferRecord

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Theme.success)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.l10n.receivedFromSender(file: record.fileName, sender: record.peerName))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(model.l10n.receivedFileReady)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            Button(model.l10n.showInFinder) {
                model.openSavedFolder(for: record)
            }
            .buttonStyle(PrimaryButtonStyle())
            Button(model.l10n.openReceivedFile) {
                model.openReceivedFile(record)
            }
            .buttonStyle(SecondaryButtonStyle())
            Button(model.l10n.dismissReceivedBanner) {
                model.dismissReceivedBanner()
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(.thinMaterial)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Theme.glassDivider).frame(height: 1)
        }
    }
}

struct SentFileBanner: View {
    @Environment(AppModel.self) private var model
    let summary: SendCompletionSummary

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Theme.success)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.l10n.sentToDeviceSummary(device: summary.deviceName, count: summary.fileCount, size: FileOps.formatBytes(summary.totalBytes)))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(model.l10n.sentFileReady)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            Button(model.l10n.viewHistory) {
                model.openHistoryFromBanner()
            }
            .buttonStyle(PrimaryButtonStyle())
            Button(model.l10n.dismissReceivedBanner) {
                model.dismissSentBanner()
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(.thinMaterial)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Theme.glassDivider).frame(height: 1)
        }
    }
}

struct ReceiveConfirmView: View {
    @Environment(AppModel.self) private var model
    let request: IncomingReceiveRequest

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(model.l10n.incomingTitle(request.senderName))
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            labeled(model.l10n.file, request.fileName)
            labeled(model.l10n.size, FileOps.formatBytes(request.size))
            labeled(model.l10n.count, model.l10n.oneFile)
            labeled(model.l10n.saveTo, (request.saveDirectory.path as NSString).abbreviatingWithTildeInPath)
            if request.hasConflict {
                Text(CopyText.nameConflict)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.warning)
            }
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let remain = max(0, Int(ceil(request.expiresAt.timeIntervalSince(context.date))))
                Text(model.l10n.receiveTimeoutHint(remain))
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
            }
            HStack {
                Button(model.l10n.decline) { model.resolveIncoming(.reject) }
                    .buttonStyle(SecondaryButtonStyle())
                    .keyboardShortcut(.cancelAction)
                Spacer()
                if request.hasConflict {
                    Button(model.l10n.keepBoth) { model.resolveIncoming(.accept(overwrite: false)) }
                        .buttonStyle(SecondaryButtonStyle())
                    Button(model.l10n.overwrite) { model.resolveIncoming(.accept(overwrite: true)) }
                        .buttonStyle(PrimaryButtonStyle())
                } else {
                    Button(model.l10n.accept) { model.resolveIncoming(.accept(overwrite: false)) }
                        .buttonStyle(PrimaryButtonStyle())
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(24)
        .frame(width: 440)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusXL, style: .continuous))
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 88, alignment: .leading)
            Text(value)
                .foregroundStyle(Theme.textPrimary)
            Spacer()
        }
        .font(.system(size: 13))
    }
}

struct SidebarView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                OsbridgeMarkView(size: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Osbridge")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(model.deviceName)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 22)
            .padding(.bottom, 22)

            VStack(spacing: 4) {
                ForEach(SidebarItem.allCases) { item in
                    Button {
                        if item == .chat {
                            model.openChatRoom()
                        } else {
                            model.sidebar = item
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: item.symbol)
                                .frame(width: 16)
                            Text(item.title)
                            Spacer()
                            if item == .history, !model.activeTransfers.isEmpty {
                                Text("\(model.activeTransfers.count)")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(Theme.accentDark)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Theme.card, in: Capsule())
                            }
                            if item == .chat, model.unreadChatCount > 0 {
                                Text("\(model.unreadChatCount)")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(Theme.accentDark)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Theme.card, in: Capsule())
                            }
                        }
                        .font(.system(size: 14, weight: model.sidebar == item ? .semibold : .medium))
                        .foregroundStyle(model.sidebar == item ? Theme.accentDark : Theme.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background {
                            if model.sidebar == item {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Theme.accent.opacity(0.13))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(Theme.accent.opacity(0.18), lineWidth: 1)
                                    }
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)

            Spacer()

            HStack(spacing: 8) {
                Circle()
                    .fill(model.networkStatus == .connected || model.networkStatus == .scanning ? Theme.success : Theme.warning)
                    .frame(width: 8, height: 8)
                Text(model.networkStatus.title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
            }
            .padding(16)
        }
        .background(.thinMaterial)
        .overlay(alignment: .trailing) {
            Rectangle().fill(Theme.glassDivider).frame(width: 1)
        }
    }
}

struct HeaderBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(model.networkStatus.title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                Text(model.sidebar.title)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
            }
            Spacer()
            HStack(spacing: 8) {
                ConnectedStatusArt(online: model.isListening && model.hasNetwork && !model.needsLocalNetworkPermission)
                    .scaleEffect(0.55)
                    .frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.isListening && !model.needsLocalNetworkPermission ? model.l10n.connected : model.l10n.notReady)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(model.l10n.nearbyDeviceCount(model.onlineDevices.count))
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            Button {
                model.showHelp = true
            } label: {
                Image(systemName: "questionmark.circle")
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.textSecondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(model.l10n.help)
        }
        .padding(.horizontal, 24)
        .frame(height: 78)
        .background(.thinMaterial)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Theme.glassDivider).frame(height: 1)
        }
    }
}

struct HelpView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(model.l10n.howToUse)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Text(model.l10n.helpStep1)
            Text(model.l10n.helpStep2)
            Text(model.l10n.helpStep3)
            Text(model.l10n.helpStep4)
            Text(model.l10n.helpStep5)
            HStack {
                Spacer()
                Button(model.l10n.close) { dismiss() }
                    .buttonStyle(SecondaryButtonStyle())
                    .keyboardShortcut(.cancelAction)
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(Theme.textPrimary)
        .padding(24)
        .frame(width: 420)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusXL, style: .continuous))
    }
}

enum DropLoader {
    static func load(_ providers: [NSItemProvider], completion: @escaping ([URL]) -> Void) {
        let group = DispatchGroup()
        var urls: [URL] = []
        let lock = NSLock()
        for provider in providers {
            group.enter()
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                defer { group.leave() }
                var url: URL?
                if let data = item as? Data {
                    url = URL(dataRepresentation: data, relativeTo: nil)
                } else if let value = item as? URL {
                    url = value
                }
                if let url {
                    lock.lock()
                    urls.append(url)
                    lock.unlock()
                }
            }
        }
        group.notify(queue: .main) {
            completion(urls)
        }
    }
}
