import AppKit
import Foundation
import Network
import os
import SwiftUI

@MainActor
@Observable
final class AppModel {
    var sidebar: SidebarItem = .overview
    var devices: [PeerDevice] = []
    var selectedDeviceId: String?
    var transfers: [TransferRecord] = []
    var pendingFiles: [LocalFileItem] = []
    var deviceName: String
    var downloadDirectory: URL
    var listenPort: UInt16 = OsbridgeProtocol.transferPort
    var isListening = false
    var isDiscovering = false
    var discoveryFailed = false
    var hasNetwork = true
    var statusMessage = "正在启动局域网服务…"
    var lastError: String?
    var isDropTargeted = false
    var showHelp = false
    var sendStep = 1
    var sendPhase: SendPhase = .idle
    var autoReceiveFiles = false
    var launchAtLogin = false
    var keepInMenuBar = false
    var appearance: AppAppearance = .system
    var incomingRequest: IncomingReceiveRequest?
    var pendingDeleteLocalFile: TransferRecord?
    var showClearHistoryConfirm = false

    let deviceId: String

    private let discovery = DiscoveryService()
    private let inbox: HTTPInboxServer
    private let pathMonitor = NWPathMonitor()
    private var isSending = false
    private var servicesRunning = false
    private var receiveContinuation: CheckedContinuation<ReceiveDecision, Never>?
    private var incomingQueue: [IncomingReceiveRequest] = []
    private var incomingWaiters: [UUID: CheckedContinuation<ReceiveDecision, Never>] = [:]
    private let peerState = OSAllocatedUnfairLock(initialState: PeerShareState())

    var selectedDevice: PeerDevice? {
        devices.first { $0.id == selectedDeviceId && $0.isOnline }
    }

    var selectedDeviceRecord: PeerDevice? {
        devices.first { $0.id == selectedDeviceId }
    }

    var onlineDevices: [PeerDevice] {
        devices.filter(\.isOnline)
    }

    var recentTransfers: [TransferRecord] {
        Array(transfers.prefix(4))
    }

    var activeTransfers: [TransferRecord] {
        transfers.filter { $0.status == .queued || $0.status == .transferring }
    }

    var pendingTotalBytes: Int64 {
        pendingFiles.reduce(0) { $0 + $1.size }
    }

    var networkStatus: NetworkStatus {
        if !hasNetwork { return .offline }
        if discoveryFailed { return .discoveryFailed }
        if isDiscovering && onlineDevices.isEmpty { return .scanning }
        if isListening { return .connected }
        return .scanning
    }

    var canSend: Bool {
        selectedDevice != nil && !pendingFiles.isEmpty && sendPhase == .idle && hasNetwork
    }

    var sendButtonTitle: String {
        switch sendPhase {
        case .sending: return "传输中…"
        case .completed: return "传输完成"
        case .idle: return "开始发送"
        }
    }

    var abbreviatedDownloadPath: String {
        (downloadDirectory.path as NSString).abbreviatingWithTildeInPath
    }

    init() {
        let storedName = UserDefaults.standard.string(forKey: "deviceName")
        let host = Host.current().localizedName ?? "Mac"
        let resolvedName = (storedName?.isEmpty == false) ? storedName! : host
        let resolvedId = UserDefaults.standard.string(forKey: "deviceId") ?? UUID().uuidString
        UserDefaults.standard.set(resolvedId, forKey: "deviceId")

        let resolvedDownload: URL
        if let path = UserDefaults.standard.string(forKey: "downloadDirectory") {
            resolvedDownload = URL(fileURLWithPath: path, isDirectory: true)
        } else {
            resolvedDownload = FileOps.defaultDownloadDirectory()
        }

        self.deviceName = resolvedName
        self.deviceId = resolvedId
        self.downloadDirectory = resolvedDownload
        self.inbox = HTTPInboxServer(downloadDirectory: resolvedDownload)
        self.transfers = HistoryStore.load()
        let storedAutoReceive = UserDefaults.standard.bool(forKey: "autoReceiveFiles")
        self.autoReceiveFiles = storedAutoReceive
        self.peerState.withLock { $0.autoReceive = storedAutoReceive }
        self.launchAtLogin = UserDefaults.standard.bool(forKey: "launchAtLogin") || LoginItemService.isEnabled
        self.keepInMenuBar = UserDefaults.standard.bool(forKey: "keepInMenuBar")
        if let rawAppearance = UserDefaults.standard.string(forKey: "appearance"),
           let storedAppearance = AppAppearance(rawValue: rawAppearance) {
            self.appearance = storedAppearance
        }
        applyAppearance()
    }

    func start() {
        AppDelegate.model = self
        NotificationService.requestPermission()
        startPathMonitor()
        observeWindowClose()
        startServices()
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func startServices() {
        guard !servicesRunning else { return }
        servicesRunning = true
        discoveryFailed = false

        discovery.onDevicesChanged = { [weak self] devices in
            Task { @MainActor in
                guard let self else { return }
                self.devices = devices
                self.isDiscovering = true
                self.peerState.withLock { $0.knownPeerIds = Set(devices.map(\.id)) }
                if let selected = self.selectedDeviceId,
                   devices.contains(where: { $0.id == selected && $0.isOnline }) == false {
                    if devices.contains(where: { $0.id == selected }) == false {
                        self.selectedDeviceId = devices.first(where: \.isOnline)?.id
                    }
                } else if self.selectedDeviceId == nil {
                    self.selectedDeviceId = devices.first(where: \.isOnline)?.id
                }
            }
        }
        discovery.onFailed = { [weak self] message in
            Task { @MainActor in
                self?.discoveryFailed = true
                self?.isDiscovering = false
                self?.lastError = CopyText.firewall
                self?.statusMessage = message
            }
        }

        inbox.onReady = { [weak self] port in
            Task { @MainActor in
                self?.listenPort = port
                self?.isListening = true
                self?.statusMessage = "Osbridge 正在局域网内监听"
            }
        }
        inbox.onFailed = { [weak self] _ in
            Task { @MainActor in
                self?.isListening = false
                self?.lastError = CopyText.firewall
                self?.statusMessage = CopyText.firewall
            }
        }
        inbox.onReceived = { [weak self] file in
            Task { @MainActor in
                self?.handleReceived(file)
            }
        }
        inbox.onReceiveFailed = { [weak self] message in
            Task { @MainActor in
                self?.lastError = message
            }
        }
        inbox.onConfirm = { [weak self] request in
            await self?.waitForDecision(request) ?? .reject
        }
        inbox.shouldAutoReceive = { [weak self] senderId in
            guard let self else { return false }
            return self.peerState.withLock { $0.autoReceive && $0.knownPeerIds.contains(senderId) }
        }
        inbox.autoReceive = false
        inbox.downloadDirectory = downloadDirectory

        inbox.start()
        discovery.start(deviceId: deviceId, deviceName: deviceName)
    }

    func stopServices() {
        guard servicesRunning else { return }
        servicesRunning = false
        discovery.stop()
        inbox.stop()
        isListening = false
        isDiscovering = false
        statusMessage = "已停止局域网服务"
        if let continuation = receiveContinuation {
            receiveContinuation = nil
            continuation.resume(returning: .reject)
        }
        for waiter in incomingWaiters.values {
            waiter.resume(returning: .reject)
        }
        incomingWaiters.removeAll()
        incomingQueue.removeAll()
        incomingRequest = nil
    }

    func handleWindowClosed() {
        if keepInMenuBar {
            return
        }
        stopServices()
    }

    func updateDeviceName(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        deviceName = trimmed
        UserDefaults.standard.set(trimmed, forKey: "deviceName")
        discovery.update(deviceName: trimmed)
    }

    func setAutoReceive(_ enabled: Bool) {
        autoReceiveFiles = enabled
        peerState.withLock { $0.autoReceive = enabled }
        UserDefaults.standard.set(enabled, forKey: "autoReceiveFiles")
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try LoginItemService.setEnabled(enabled)
            launchAtLogin = enabled
            UserDefaults.standard.set(enabled, forKey: "launchAtLogin")
        } catch {
            lastError = CopyText.noPermission
            launchAtLogin = LoginItemService.isEnabled
        }
    }

    func setKeepInMenuBar(_ enabled: Bool) {
        keepInMenuBar = enabled
        UserDefaults.standard.set(enabled, forKey: "keepInMenuBar")
    }

    func setAppearance(_ appearance: AppAppearance) {
        self.appearance = appearance
        UserDefaults.standard.set(appearance.rawValue, forKey: "appearance")
        applyAppearance()
    }

    private func applyAppearance() {
        switch appearance {
        case .system:
            NSApp.appearance = nil
        case .light:
            NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    func chooseDownloadDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "选择"
        panel.directoryURL = downloadDirectory
        if panel.runModal() == .OK, let url = panel.url {
            downloadDirectory = url
            inbox.downloadDirectory = url
            UserDefaults.standard.set(url.path, forKey: "downloadDirectory")
        }
    }

    func revealDownloads() {
        NSWorkspace.shared.open(downloadDirectory)
    }

    func chooseFilesAndSend() {
        sidebar = .send
        chooseFiles()
    }

    func chooseFiles() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "添加"
        if panel.runModal() == .OK {
            addFiles(panel.urls)
        }
    }

    func addFiles(_ urls: [URL]) {
        do {
            let items = try FileOps.collectItems(from: urls).filter { !$0.isDirectory }
            for item in items where pendingFiles.contains(where: { $0.url == item.url }) == false {
                pendingFiles.append(item)
            }
            if selectedDevice != nil {
                sendStep = 2
            }
        } catch {
            lastError = CopyText.fileMissing
        }
    }

    func removePending(_ item: LocalFileItem) {
        guard sendPhase != .sending else { return }
        pendingFiles.removeAll { $0.url == item.url }
    }

    func sendPending() {
        guard hasNetwork else {
            lastError = CopyText.noNetwork
            return
        }
        guard let device = selectedDevice else {
            if selectedDeviceRecord?.isOnline == false {
                lastError = CopyText.deviceOffline
            } else {
                lastError = OsbridgeError.noDevice.localizedDescription
            }
            return
        }
        guard !pendingFiles.isEmpty else {
            lastError = OsbridgeError.noFiles.localizedDescription
            return
        }
        let missing = pendingFiles.contains { !FileManager.default.fileExists(atPath: $0.url.path) }
        if missing {
            lastError = CopyText.fileMissing
            return
        }
        let files = pendingFiles
        send(files: files, to: device)
    }

    func retry(_ record: TransferRecord) {
        guard record.direction == .sending else { return }
        guard let device = devices.first(where: { $0.id == record.peerId && $0.isOnline }) ?? selectedDevice else {
            lastError = CopyText.deviceOffline
            return
        }
        let urls = record.sourcePaths.map { URL(fileURLWithPath: $0) }
        if urls.contains(where: { !FileManager.default.fileExists(atPath: $0.path) }) {
            lastError = CopyText.fileMissing
            return
        }
        do {
            let files = try FileOps.collectItems(from: urls).filter { !$0.isDirectory }
            send(files: files, to: device)
        } catch {
            lastError = CopyText.fileMissing
        }
    }

    func openSavedFolder(for record: TransferRecord) {
        if let path = record.savedPath {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        } else {
            revealDownloads()
        }
    }

    func deleteRecord(_ record: TransferRecord) {
        transfers.removeAll { $0.id == record.id }
        persistHistory()
    }

    func requestDeleteLocalFile(_ record: TransferRecord) {
        pendingDeleteLocalFile = record
    }

    func confirmDeleteLocalFile() {
        guard let record = pendingDeleteLocalFile else { return }
        if let path = record.savedPath {
            try? FileManager.default.removeItem(atPath: path)
        }
        pendingDeleteLocalFile = nil
    }

    func clearHistory() {
        transfers.removeAll { $0.status == .completed || $0.status == .failed }
        persistHistory()
        showClearHistoryConfirm = false
    }

    func resolveIncoming(_ decision: ReceiveDecision) {
        guard let request = incomingRequest else { return }
        incomingRequest = nil
        if let waiter = incomingWaiters.removeValue(forKey: request.id) {
            waiter.resume(returning: decision)
        }
        presentNextIncoming()
    }

    private func waitForDecision(_ request: IncomingReceiveRequest) async -> ReceiveDecision {
        await withCheckedContinuation { continuation in
            Task { @MainActor in
                self.incomingWaiters[request.id] = continuation
                self.incomingQueue.append(request)
                NotificationService.notify(
                    title: request.senderName,
                    body: "想发送 \(request.fileName)"
                )
                self.presentNextIncoming()
                NSApp.activate(ignoringOtherApps: true)
            }
        }
    }

    private func presentNextIncoming() {
        guard incomingRequest == nil, let next = incomingQueue.first else { return }
        incomingQueue.removeFirst()
        incomingRequest = next
    }

    private func send(files: [LocalFileItem], to device: PeerDevice) {
        guard !isSending else { return }
        isSending = true
        sendPhase = .sending
        sidebar = .send

        Task {
            var allSucceeded = true
            for file in files {
                var record = TransferRecord(
                    id: UUID(),
                    peerName: device.name,
                    peerId: device.id,
                    direction: .sending,
                    fileName: file.url.lastPathComponent,
                    fileCount: 1,
                    totalBytes: file.size,
                    transferredBytes: 0,
                    status: .transferring,
                    startedAt: Date(),
                    finishedAt: nil,
                    errorMessage: nil,
                    savedPath: nil,
                    sourcePaths: [file.url.path]
                )
                upsert(record)

                let meter = ProgressMeter()
                do {
                    try await FileSender.send(
                        fileURL: file.url,
                        remoteName: file.url.lastPathComponent,
                        to: device,
                        senderName: deviceName,
                        senderId: deviceId,
                        onProgress: { sent in
                            Task { @MainActor in
                                guard meter.shouldPublish(sent: sent, total: file.size) else { return }
                                record.transferredBytes = sent
                                record.bytesPerSecond = meter.bytesPerSecond
                                self.upsert(record)
                            }
                        }
                    )
                    record.status = .completed
                    record.transferredBytes = file.size
                    record.bytesPerSecond = 0
                    record.finishedAt = Date()
                    upsert(record)
                    NotificationService.notify(title: "发送完成", body: "\(file.url.lastPathComponent) 已发送到 \(device.name)")
                } catch {
                    allSucceeded = false
                    record.status = .failed
                    record.errorMessage = Self.mapSendError(error)
                    record.finishedAt = Date()
                    upsert(record)
                    lastError = record.errorMessage
                    NotificationService.notify(title: "发送失败", body: file.url.lastPathComponent)
                }
            }
            isSending = false
            if allSucceeded {
                pendingFiles = []
                sendPhase = .completed
                try? await Task.sleep(nanoseconds: 1_400_000_000)
                if sendPhase == .completed {
                    sendPhase = .idle
                }
            } else {
                sendPhase = .idle
            }
        }
    }

    private func handleReceived(_ file: HTTPInboxServer.IncomingFile) {
        let record = TransferRecord(
            id: UUID(),
            peerName: file.senderName,
            peerId: file.senderId,
            direction: .receiving,
            fileName: file.fileName,
            fileCount: 1,
            totalBytes: file.size,
            transferredBytes: file.size,
            status: .completed,
            startedAt: Date(),
            finishedAt: Date(),
            errorMessage: nil,
            savedPath: file.savedURL.path,
            sourcePaths: []
        )
        upsert(record)
        NotificationService.notify(
            title: "接收完成",
            body: "来自 \(file.senderName) 的 \(file.fileName) 已保存",
            userInfo: ["path": file.savedURL.path]
        )
    }

    private func upsert(_ record: TransferRecord) {
        if let index = transfers.firstIndex(where: { $0.id == record.id }) {
            transfers[index] = record
        } else {
            transfers.insert(record, at: 0)
        }
        persistHistory()
    }

    private func persistHistory() {
        HistoryStore.save(transfers.filter { $0.status == .completed || $0.status == .failed })
    }

    private func observeWindowClose() {
        NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let window = notification.object as? NSWindow else { return }
            guard window.title == "Osbridge" else { return }
            Task { @MainActor in
                self?.handleWindowClosed()
            }
        }
    }

    private func startPathMonitor() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                self?.hasNetwork = path.status == .satisfied
                if path.status != .satisfied {
                    self?.statusMessage = CopyText.noNetwork
                }
            }
        }
        pathMonitor.start(queue: DispatchQueue(label: "osbridge.path"))
    }

    private static func mapSendError(_ error: Error) -> String {
        if let osError = error as? OsbridgeError, let text = osError.errorDescription {
            return text
        }
        let nsError = error as NSError
        if nsError.domain == NSPOSIXErrorDomain && nsError.code == Int(ENOSPC) {
            return CopyText.diskFull
        }
        if nsError.domain == NSCocoaErrorDomain {
            if nsError.code == NSFileWriteOutOfSpaceError {
                return CopyText.diskFull
            }
            if nsError.code == NSFileReadNoPermissionError || nsError.code == NSFileWriteNoPermissionError {
                return CopyText.noPermission
            }
            if nsError.code == NSFileNoSuchFileError || nsError.code == NSFileReadNoSuchFileError {
                return CopyText.fileMissing
            }
        }
        return CopyText.sendFailed
    }
}

private struct PeerShareState: Sendable {
    var knownPeerIds: Set<String> = []
    var autoReceive = false
}

final class ProgressMeter: @unchecked Sendable {
    private let lock = NSLock()
    private var lastPublish = Date.distantPast
    private var lastBytes: Int64 = 0
    private var lastSample = Date()
    var bytesPerSecond: Double = 0

    func shouldPublish(sent: Int64, total: Int64) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let now = Date()
        let elapsed = now.timeIntervalSince(lastSample)
        if elapsed > 0 {
            bytesPerSecond = Double(max(0, sent - lastBytes)) / elapsed
        }
        if sent >= total || now.timeIntervalSince(lastPublish) >= 0.25 {
            lastPublish = now
            lastBytes = sent
            lastSample = now
            return true
        }
        return false
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    static weak var model: AppModel?

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !(Self.model?.keepInMenuBar ?? false)
    }

    func applicationWillTerminate(_ notification: Notification) {
        Self.model?.stopServices()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            sender.windows.first?.makeKeyAndOrderFront(nil)
        }
        return true
    }
}

extension LocalFileItem: Identifiable {
    var id: String { url.path }
}
