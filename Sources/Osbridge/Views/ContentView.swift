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
                Group {
                    switch model.sidebar {
                    case .overview: OverviewView()
                    case .send: SendView()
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
        }
        .sheet(item: Binding(
            get: { model.incomingRequest },
            set: { if $0 == nil { model.resolveIncoming(.reject) } }
        )) { request in
            ReceiveConfirmView(request: request)
        }
        .alert("提示", isPresented: Binding(
            get: { model.lastError != nil },
            set: { if !$0 { model.lastError = nil } }
        )) {
            Button("好", role: .cancel) { model.lastError = nil }
        } message: {
            Text(model.lastError ?? "")
        }
        .alert("删除本地文件", isPresented: Binding(
            get: { model.pendingDeleteLocalFile != nil },
            set: { if !$0 { model.pendingDeleteLocalFile = nil } }
        )) {
            Button("取消", role: .cancel) { model.pendingDeleteLocalFile = nil }
            Button("删除文件", role: .destructive) { model.confirmDeleteLocalFile() }
        } message: {
            Text("这会删除磁盘上的文件，记录仍可单独删除。")
        }
        .alert("清空传输记录", isPresented: Binding(
            get: { model.showClearHistoryConfirm },
            set: { model.showClearHistoryConfirm = $0 }
        )) {
            Button("取消", role: .cancel) { model.showClearHistoryConfirm = false }
            Button("清空", role: .destructive) { model.clearHistory() }
        } message: {
            Text("只会删除应用中的记录，不会删除本地文件。")
        }
    }
}

struct ReceiveConfirmView: View {
    @Environment(AppModel.self) private var model
    let request: IncomingReceiveRequest

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("\(request.senderName) 想发送文件")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            labeled("文件", request.fileName)
            labeled("大小", FileOps.formatBytes(request.size))
            labeled("数量", "1 个文件")
            labeled("保存位置", (request.saveDirectory.path as NSString).abbreviatingWithTildeInPath)
            if request.hasConflict {
                Text(CopyText.nameConflict)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.warning)
            }
            HStack {
                Button("拒绝") { model.resolveIncoming(.reject) }
                    .buttonStyle(SecondaryButtonStyle())
                    .keyboardShortcut(.cancelAction)
                Spacer()
                if request.hasConflict {
                    Button("保留两个文件") { model.resolveIncoming(.accept(overwrite: false)) }
                        .buttonStyle(SecondaryButtonStyle())
                    Button("覆盖") { model.resolveIncoming(.accept(overwrite: true)) }
                        .buttonStyle(PrimaryButtonStyle())
                } else {
                    Button("接收") { model.resolveIncoming(.accept(overwrite: false)) }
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
                .frame(width: 72, alignment: .leading)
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
                        model.sidebar = item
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
                Text(model.networkStatus.rawValue)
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
                Text(model.networkStatus.rawValue)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                Text(model.sidebar.title)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
            }
            Spacer()
            HStack(spacing: 8) {
                ConnectedStatusArt(online: model.isListening && model.hasNetwork)
                    .scaleEffect(0.55)
                    .frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.isListening ? "已连接" : "未就绪")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("\(model.onlineDevices.count) 台附近设备")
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
            .accessibilityLabel("使用说明")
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
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("如何使用 Osbridge")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Text("1. 两台电脑连接同一局域网，并打开 Osbridge。")
            Text("2. 在发送文件页选择对方设备。")
            Text("3. 拖入或选择文件后开始发送。")
            Text("4. 对方确认接收后，文件会保存到设定目录。")
            HStack {
                Spacer()
                Button("关闭") { dismiss() }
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
