import AppKit
import Foundation
import Network
import os
import SwiftUI
import UserNotifications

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
    var localNetworkPermission: LocalNetworkPermissionStatus = LocalNetworkPermissionService.isRequired ? .unknown : .notRequired
    var isRequestingLocalNetworkPermission = false
    var statusMessage = L10n.current.startingServices
    var lastError: String?
    var lastNotice: String?
    var isDropTargeted = false
    var showHelp = false
    var sendStep = 1
    var sendPhase: SendPhase = .idle
    var clipboardSnapshot: ClipboardSnapshot = .empty
    var chatMessages: [ChatMessage] = []
    var chatDraft = ""
    var unreadChatCount = 0
    var isSendingChat = false
    var selectedChatPeerId: String?
    var unreadChatByConversation: [String: Int] = [:]
    private var chatDrafts: [String: String] = [:]
    var autoReceiveFiles = false
    var launchAtLogin = false
    var keepInMenuBar = false
    var appearance: AppAppearance = .system
    var language: AppLanguage = .system
    var incomingRequest: IncomingReceiveRequest?
    var lastReceivedRecord: TransferRecord?
    var lastSentSummary: SendCompletionSummary?
    var pendingCameFromFolder = false
    var pendingDeleteLocalFile: TransferRecord?
    var showClearHistoryConfirm = false
    var isCheckingForUpdates = false
    var updateStatusMessage: String?
    var availableRelease: AppRelease?
    private var updateStatusKind: UpdateStatusKind?

    let deviceId: String

    private let discovery = DiscoveryService()
    private let inbox: HTTPInboxServer
    private let pathMonitor = NWPathMonitor()
    private var isSending = false
    private var sendSession: TransferSession?
    private var incomingTimeoutTasks: [UUID: Task<Void, Never>] = [:]
    private var servicesRunning = false
    private var didCheckUpdatesOnLaunch = false
    private var permissionMonitorTask: Task<Void, Never>?
    private var didObserveAppActivation = false
    private var lastPasteboardChangeCount = -1
    private var permissionMonitorStartedAt = Date()
    private var receiveContinuation: CheckedContinuation<ReceiveDecision, Never>?
    private var incomingQueue: [IncomingReceiveRequest] = []
    private var incomingWaiters: [UUID: CheckedContinuation<ReceiveDecision, Never>] = [:]
    private let peerState = OSAllocatedUnfairLock(initialState: PeerShareState())

    var selectedChatConversationId: String {
        selectedChatPeerId ?? ChatConversation.broadcastId
    }

    var visibleChatMessages: [ChatMessage] {
        chatMessages.filter { $0.conversationId == selectedChatConversationId }
    }

    var selectedChatPeer: PeerDevice? {
        guard let selectedChatPeerId else { return nil }
        return devices.first { $0.id == selectedChatPeerId }
    }

    var chatPeers: [PeerDevice] {
        var seen: Set<String> = []
        var peers: [PeerDevice] = []
        for device in devices where seen.insert(device.id).inserted {
            peers.append(device)
        }
        for message in chatMessages where message.isDirect {
            let peerId = message.conversationId
            guard seen.insert(peerId).inserted else { continue }
            peers.append(
                PeerDevice(
                    id: peerId,
                    name: message.isLocal ? (message.recipientName ?? peerId) : message.senderName,
                    host: "",
                    port: OsbridgeProtocol.transferPort,
                    platform: .unknown,
                    lastSeen: message.sentAt,
                    isOnline: false
                )
            )
        }
        return peers.sorted { lhs, rhs in
            if lhs.isOnline != rhs.isOnline { return lhs.isOnline && !rhs.isOnline }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    var canSendChat: Bool {
        let hasText = !chatDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        guard hasText, !isSendingChat, hasNetwork else { return false }
        if let peerId = selectedChatPeerId {
            return devices.contains { $0.id == peerId && $0.isOnline }
        }
        return true
    }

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

    var isWaitingForAccept: Bool {
        activeTransfers.contains { $0.isWaitingForAccept }
    }

    var pendingTotalBytes: Int64 {
        pendingFiles.reduce(0) { $0 + $1.size }
    }

    var shouldRecommendArchive: Bool {
        pendingCameFromFolder || pendingFiles.count >= OsbridgeProtocol.archiveRecommendFileCount
    }

    var networkStatus: NetworkStatus {
        if !hasNetwork { return .offline }
        if localNetworkPermission == .denied { return .permissionDenied }
        if discoveryFailed { return .discoveryFailed }
        if isDiscovering && onlineDevices.isEmpty { return .scanning }
        if isListening { return .connected }
        return .scanning
    }

    var needsLocalNetworkPermission: Bool {
        localNetworkPermission == .denied
    }

    var localNetworkPermissionStatusText: String {
        switch localNetworkPermission {
        case .notRequired, .granted:
            return l10n.localNetworkPermissionGranted
        case .denied:
            return l10n.localNetworkPermissionDenied
        case .requesting:
            return l10n.requestingLocalNetworkPermission
        case .unknown:
            return l10n.localNetworkPermissionUnknown
        }
    }

    var canSend: Bool {
        selectedDevice != nil && !pendingFiles.isEmpty && sendPhase == .idle && hasNetwork
    }

    var canSendClipboard: Bool {
        selectedDevice != nil && clipboardSnapshot.isSendable && sendPhase == .idle && hasNetwork
    }

    var sendButtonTitle: String {
        switch sendPhase {
        case .sending: return isWaitingForAccept ? l10n.waitingForAccept : l10n.sending
        case .completed: return l10n.sendCompleted
        case .idle: return l10n.startSending
        }
    }

    var resolvedLanguage: ResolvedLanguage {
        language.resolved
    }

    var l10n: L10n {
        L10n(language: resolvedLanguage)
    }

    var presentedNotice: String? {
        lastError ?? lastNotice
    }

    func clearNotice() {
        lastError = nil
        lastNotice = nil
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
        let loadedChat = ChatStore.load()
        let recoveredChat = loadedChat.map { message in
            var updated = message
            if updated.isLocal && updated.status == .sending {
                updated.status = .failed
            }
            return updated
        }
        self.chatMessages = recoveredChat
        if recoveredChat != loadedChat {
            ChatStore.save(recoveredChat)
        }
        let storedAutoReceive = UserDefaults.standard.bool(forKey: "autoReceiveFiles")
        self.autoReceiveFiles = storedAutoReceive
        self.peerState.withLock { $0.autoReceive = storedAutoReceive }
        self.launchAtLogin = UserDefaults.standard.bool(forKey: "launchAtLogin") || LoginItemService.isEnabled
        self.keepInMenuBar = UserDefaults.standard.bool(forKey: "keepInMenuBar")
        if let rawAppearance = UserDefaults.standard.string(forKey: "appearance"),
           let storedAppearance = AppAppearance(rawValue: rawAppearance) {
            self.appearance = storedAppearance
        }
        if let rawLanguage = UserDefaults.standard.string(forKey: "language"),
           let storedLanguage = AppLanguage(rawValue: rawLanguage) {
            self.language = storedLanguage
        }
        LanguageStore.setPreference(self.language)
        applyAppearance()
    }

    func start() {
        AppDelegate.model = self
        NotificationService.requestPermission()
        UNUserNotificationCenter.current().delegate = NotificationResponseHandler.shared
        NotificationResponseHandler.shared.onOpenPath = { [weak self] path in
            Task { @MainActor in
                self?.revealReceivedPath(path)
            }
        }
        startPathMonitor()
        observeWindowClose()
        observeAppActivation()
        startServices()
        refreshClipboard()
        permissionMonitorStartedAt = Date()
        startLocalNetworkPermissionMonitor()
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        checkForUpdatesOnLaunch()
    }

    func checkForUpdatesOnLaunch() {
        guard !didCheckUpdatesOnLaunch else { return }
        didCheckUpdatesOnLaunch = true
        Task {
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            checkForUpdates(manual: false)
        }
    }

    func checkForUpdates(manual: Bool = true, presentResult: Bool = true) {
        guard !isCheckingForUpdates else { return }
        isCheckingForUpdates = true
        if manual {
            setUpdateStatus(.checking)
        }

        Task {
            do {
                let release = try await UpdateChecker.fetchLatestRelease()
                availableRelease = release
                if AppVersion.isNewer(release.version, than: OsbridgeProtocol.appVersion) {
                    setUpdateStatus(.available(release.version))
                    presentUpdateAvailable(release)
                } else if manual {
                    setUpdateStatus(.upToDate)
                    if presentResult {
                        presentUpdateNotice(title: l10n.checkForUpdates, message: CopyText.updateUpToDate)
                    }
                } else {
                    setUpdateStatus(nil)
                }
            } catch {
                if manual {
                    setUpdateStatus(.failed)
                    if presentResult {
                        presentUpdateNotice(title: l10n.checkForUpdates, message: CopyText.updateCheckFailed)
                    }
                }
            }
            isCheckingForUpdates = false
        }
    }

    func openLatestRelease() {
        let url = availableRelease?.pageURL ?? UpdateChecker.releasesPageURL
        NSWorkspace.shared.open(url)
    }

    private func presentUpdateAvailable(_ release: AppRelease) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = CopyText.updateAvailableTitle
        alert.informativeText = l10n.updatePrompt(latest: release.version, current: OsbridgeProtocol.appVersion)
        alert.alertStyle = .informational
        alert.addButton(withTitle: l10n.download)
        alert.addButton(withTitle: l10n.later)
        if alert.runModal() == .alertFirstButtonReturn {
            openLatestRelease()
        }
    }

    private func presentUpdateNotice(title: String, message: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .informational
        alert.addButton(withTitle: l10n.ok)
        alert.runModal()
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
                self?.statusMessage = L10n.current.listening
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
        inbox.onChat = { [weak self] packet in
            Task { @MainActor in
                self?.handleIncomingChat(packet)
            }
        }
        inbox.onConfirm = { [weak self] request in
            await self?.waitForDecision(request) ?? .reject
        }
        inbox.onConfirmAborted = { [weak self] requestId in
            Task { @MainActor in
                self?.abortIncoming(requestId, notice: L10n.current.senderCancelledTransfer)
            }
        }
        inbox.shouldAutoReceive = { [weak self] senderId in
            guard let self else { return false }
            return self.peerState.withLock { $0.autoReceive && $0.knownPeerIds.contains(senderId) }
        }
        inbox.autoReceive = false
        inbox.downloadDirectory = downloadDirectory

        inbox.start()
        discovery.start(deviceId: deviceId, deviceName: deviceName)
        LocalNetworkPermissionService.triggerAlert()
        Task { await refreshLocalNetworkPermission() }
    }

    func stopServices() {
        guard servicesRunning else { return }
        servicesRunning = false
        discovery.stop()
        inbox.stop()
        isListening = false
        isDiscovering = false
        statusMessage = l10n.servicesStopped
        sendSession?.cancel()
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
        cancelIncomingTimeouts()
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

    func setLanguage(_ language: AppLanguage) {
        self.language = language
        LanguageStore.setPreference(language)
        UserDefaults.standard.set(language.rawValue, forKey: "language")
        refreshLocalizedMessages()
    }

    private func refreshLocalizedMessages() {
        if !hasNetwork {
            statusMessage = CopyText.noNetwork
        } else if localNetworkPermission == .denied {
            statusMessage = l10n.localNetworkPermissionDeniedHint
        } else if discoveryFailed {
            statusMessage = CopyText.discoveryFailed
        } else if !servicesRunning {
            statusMessage = l10n.servicesStopped
        } else if isListening {
            statusMessage = l10n.listening
        } else {
            statusMessage = l10n.startingServices
        }

        setUpdateStatus(updateStatusKind)
    }

    private func setUpdateStatus(_ kind: UpdateStatusKind?) {
        updateStatusKind = kind
        switch kind {
        case .checking:
            updateStatusMessage = CopyText.updateChecking
        case .upToDate:
            updateStatusMessage = CopyText.updateUpToDate
        case .failed:
            updateStatusMessage = CopyText.updateCheckFailed
        case .available(let version):
            updateStatusMessage = l10n.updateAvailable(version)
        case nil:
            updateStatusMessage = nil
        }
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
        panel.prompt = l10n.choosePanel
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

    func openChatRoom() {
        sidebar = .chat
        markCurrentChatRead()
    }

    func markChatVisible() {
        markCurrentChatRead()
    }

    func selectBroadcastChat() {
        switchChatConversation(nil)
    }

    func selectPrivateChat(_ peerId: String) {
        switchChatConversation(peerId)
    }

    func insertChatEmoji(_ emoji: String) {
        chatDraft += emoji
    }

    func unreadCount(for conversationId: String) -> Int {
        unreadChatByConversation[conversationId] ?? 0
    }

    func sendChatMessage() {
        let text = chatDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            lastError = OsbridgeError.emptyChat.localizedDescription
            return
        }
        guard text.count <= OsbridgeProtocol.maxChatCharacters else {
            lastError = OsbridgeError.chatTooLong.localizedDescription
            return
        }
        guard hasNetwork else {
            lastError = CopyText.noNetwork
            return
        }
        guard !isSendingChat else { return }

        let recipient = selectedChatPeer
        if selectedChatPeerId != nil {
            guard let recipient, recipient.isOnline else {
                lastError = CopyText.deviceOffline
                return
            }
        }

        let packet = ChatPacket(
            type: OsbridgeProtocol.chatType,
            id: UUID().uuidString,
            senderId: deviceId,
            senderName: deviceName,
            text: text,
            at: Int64(Date().timeIntervalSince1970 * 1000),
            recipientId: recipient?.id
        )
        var message = ChatMessage(
            id: packet.id,
            senderId: packet.senderId,
            senderName: packet.senderName,
            text: packet.text,
            sentAt: Date(),
            isLocal: true,
            status: .sending,
            recipientId: recipient?.id,
            recipientName: recipient?.name
        )
        chatDraft = ""
        chatDrafts[selectedChatConversationId] = ""
        appendChat(message)

        let peers: [PeerDevice]
        if let recipient {
            peers = [recipient]
        } else {
            peers = onlineDevices
        }
        if peers.isEmpty {
            message.status = .sent
            updateChat(message)
            lastNotice = l10n.chatNoPeers
            return
        }

        isSendingChat = true
        Task {
            defer { isSendingChat = false }
            let results = await withTaskGroup(of: ChatDeliveryResult.self, returning: [ChatDeliveryResult].self) { group in
                for peer in peers {
                    group.addTask {
                        do {
                            try await ChatClient.send(packet, to: peer)
                            return .delivered
                        } catch let error as OsbridgeError {
                            if case .chatUnsupported = error {
                                return .unsupported
                            }
                            return .failed
                        } catch {
                            return .failed
                        }
                    }
                }
                var collected: [ChatDeliveryResult] = []
                for await result in group {
                    collected.append(result)
                }
                return collected
            }
            let delivered = results.filter { $0 == .delivered }.count
            let unsupported = results.filter { $0 == .unsupported }.count
            if delivered > 0 {
                message.status = .sent
                updateChat(message)
                if delivered < peers.count {
                    lastNotice = l10n.chatPartialFailed
                }
            } else {
                message.status = .failed
                updateChat(message)
                lastError = unsupported == peers.count ? l10n.chatUnsupported : l10n.chatSendFailed
            }
        }
    }

    func refreshClipboard() {
        lastPasteboardChangeCount = NSPasteboard.general.changeCount
        clipboardSnapshot = ClipboardService.snapshot()
    }

    func refreshClipboardIfNeeded() {
        let changeCount = NSPasteboard.general.changeCount
        guard changeCount != lastPasteboardChangeCount else { return }
        refreshClipboard()
    }

    func sendClipboard() {
        sidebar = .send
        refreshClipboard()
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
        do {
            let files = try ClipboardService.materialize()
            let oversized = FileOps.oversizedFiles(in: files)
            if !oversized.isEmpty {
                lastError = l10n.oversizedFilesRejected(oversized.count, limit: OsbridgeProtocol.maxFileSizeText)
                return
            }
            send(files: files, to: device, clearPending: false)
        } catch {
            lastError = (error as? LocalizedError)?.errorDescription ?? OsbridgeError.unsupportedClipboard.localizedDescription
        }
    }

    func chooseFiles() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = l10n.addPanel
        if panel.runModal() == .OK {
            addFiles(panel.urls)
        }
    }

    func addFiles(_ urls: [URL]) {
        do {
            let fromFolder = FileOps.containsDirectory(urls)
            let items = try FileOps.collectItems(from: urls).filter { !$0.isDirectory }
            let oversized = FileOps.oversizedFiles(in: items)
            let accepted = items.filter { OsbridgeProtocol.isFileSizeAllowed($0.size) }
            for item in accepted where pendingFiles.contains(where: { $0.url == item.url }) == false {
                pendingFiles.append(item)
            }
            if fromFolder {
                pendingCameFromFolder = true
            }
            if selectedDevice != nil {
                sendStep = 2
            }
            if !oversized.isEmpty {
                lastNotice = nil
                lastError = l10n.oversizedFilesRejected(oversized.count, limit: OsbridgeProtocol.maxFileSizeText)
            } else if fromFolder {
                lastError = nil
                lastNotice = l10n.folderExpandedHint
            } else if accepted.isEmpty {
                lastError = CopyText.fileMissing
            }
        } catch {
            lastError = CopyText.fileMissing
        }
    }

    func removePending(_ item: LocalFileItem) {
        guard sendPhase != .sending else { return }
        pendingFiles.removeAll { $0.url == item.url }
        if pendingFiles.isEmpty {
            pendingCameFromFolder = false
        }
    }

    func cancelSend() {
        guard sendPhase == .sending else { return }
        sendSession?.cancel()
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
        let oversized = FileOps.oversizedFiles(in: pendingFiles)
        if !oversized.isEmpty {
            lastError = l10n.oversizedFilesRejected(oversized.count, limit: OsbridgeProtocol.maxFileSizeText)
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
            let oversized = FileOps.oversizedFiles(in: files)
            if !oversized.isEmpty {
                lastError = l10n.oversizedFilesRejected(oversized.count, limit: OsbridgeProtocol.maxFileSizeText)
                return
            }
            send(files: files, to: device)
        } catch {
            lastError = CopyText.fileMissing
        }
    }

    func openSavedFolder(for record: TransferRecord) {
        revealReceivedPath(record.savedPath)
    }

    func openReceivedFile(_ record: TransferRecord) {
        guard let path = record.savedPath, FileManager.default.fileExists(atPath: path) else {
            revealReceivedPath(record.savedPath)
            return
        }
        NSWorkspace.shared.open(URL(fileURLWithPath: path))
    }

    func revealReceivedPath(_ path: String?) {
        guard let path, !path.isEmpty else {
            revealDownloads()
            return
        }
        let url = URL(fileURLWithPath: path)
        if FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
            return
        }
        let folder = url.deletingLastPathComponent()
        if FileManager.default.fileExists(atPath: folder.path) {
            NSWorkspace.shared.open(folder)
        } else {
            revealDownloads()
        }
        lastError = l10n.deleteLocalFileMissing
    }

    func dismissReceivedBanner() {
        lastReceivedRecord = nil
    }

    func dismissSentBanner() {
        lastSentSummary = nil
    }

    func openHistoryFromBanner() {
        sidebar = .history
        lastSentSummary = nil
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
        pendingDeleteLocalFile = nil

        guard let path = record.savedPath, !path.isEmpty else {
            presentNoticeAfterAlert(error: l10n.deleteLocalFileFailed)
            return
        }

        let fileManager = FileManager.default
        if !fileManager.fileExists(atPath: path) {
            markLocalFileDeleted(record)
            presentNoticeAfterAlert(notice: l10n.deleteLocalFileMissing)
            return
        }

        do {
            try fileManager.removeItem(atPath: path)
            markLocalFileDeleted(record)
            presentNoticeAfterAlert(notice: l10n.deleteLocalFileSucceeded)
        } catch {
            if !fileManager.fileExists(atPath: path) {
                markLocalFileDeleted(record)
                presentNoticeAfterAlert(notice: l10n.deleteLocalFileMissing)
            } else {
                presentNoticeAfterAlert(error: Self.mapDeleteError(error))
            }
        }
    }

    private func markLocalFileDeleted(_ record: TransferRecord) {
        guard let index = transfers.firstIndex(where: { $0.id == record.id }) else { return }
        transfers[index].localFileDeleted = true
        persistHistory()
    }

    private func presentNoticeAfterAlert(notice: String? = nil, error: String? = nil) {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 200_000_000)
            if let error {
                lastNotice = nil
                lastError = error
            } else if let notice {
                lastError = nil
                lastNotice = notice
            }
        }
    }

    func clearHistory() {
        transfers.removeAll { $0.status.isFinished }
        persistHistory()
        showClearHistoryConfirm = false
    }

    func resolveIncoming(_ decision: ReceiveDecision) {
        guard let request = incomingRequest else { return }
        finishIncoming(request.id, decision: decision)
    }

    private func waitForDecision(_ request: IncomingReceiveRequest) async -> ReceiveDecision {
        await withCheckedContinuation { continuation in
            Task { @MainActor in
                self.incomingWaiters[request.id] = continuation
                self.incomingQueue.append(request)
                self.scheduleIncomingTimeout(request)
                NotificationService.notify(
                    title: request.senderName,
                    body: L10n.current.wantsToSend(request.fileName)
                )
                self.presentNextIncoming()
                NSApp.activate(ignoringOtherApps: true)
            }
        }
    }

    private func scheduleIncomingTimeout(_ request: IncomingReceiveRequest) {
        incomingTimeoutTasks[request.id]?.cancel()
        let delay = max(0, request.expiresAt.timeIntervalSinceNow)
        incomingTimeoutTasks[request.id] = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self.abortIncoming(request.id, notice: self.l10n.receiveTimedOut)
        }
    }

    private func abortIncoming(_ requestId: UUID, notice: String?) {
        guard incomingWaiters[requestId] != nil || incomingRequest?.id == requestId || incomingQueue.contains(where: { $0.id == requestId }) else {
            return
        }
        if let notice {
            lastNotice = notice
        }
        finishIncoming(requestId, decision: .reject)
    }

    private func finishIncoming(_ requestId: UUID, decision: ReceiveDecision) {
        incomingTimeoutTasks[requestId]?.cancel()
        incomingTimeoutTasks[requestId] = nil
        if incomingRequest?.id == requestId {
            incomingRequest = nil
        }
        incomingQueue.removeAll { $0.id == requestId }
        if let waiter = incomingWaiters.removeValue(forKey: requestId) {
            waiter.resume(returning: decision)
        }
        presentNextIncoming()
    }

    private func cancelIncomingTimeouts() {
        for task in incomingTimeoutTasks.values {
            task.cancel()
        }
        incomingTimeoutTasks.removeAll()
    }

    private func presentNextIncoming() {
        guard incomingRequest == nil, let next = incomingQueue.first else { return }
        incomingQueue.removeFirst()
        incomingRequest = next
    }

    private func send(files: [LocalFileItem], to device: PeerDevice, clearPending: Bool = true) {
        guard !isSending else { return }
        isSending = true
        sendPhase = .sending
        sidebar = .send
        let session = TransferSession()
        sendSession = session

        Task {
            var allSucceeded = true
            var stoppedEarly = false
            var succeededCount = 0
            var succeededBytes: Int64 = 0
            for file in files {
                if session.isCancelled {
                    stoppedEarly = true
                    allSucceeded = false
                    break
                }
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
                        session: session,
                        onProgress: { sent in
                            Task { @MainActor in
                                guard meter.shouldPublish(sent: sent, total: file.size) else { return }
                                self.updateTransferProgress(id: record.id, sent: sent, bytesPerSecond: meter.bytesPerSecond)
                            }
                        }
                    )
                    record.status = .completed
                    record.transferredBytes = file.size
                    record.bytesPerSecond = 0
                    record.finishedAt = Date()
                    upsert(record)
                    succeededCount += 1
                    succeededBytes += file.size
                } catch {
                    allSucceeded = false
                    let cancelled = session.isCancelled || Self.isCancelled(error)
                    record.status = cancelled ? .cancelled : .failed
                    record.errorMessage = cancelled ? l10n.sendCancelled : Self.mapSendError(error)
                    record.finishedAt = Date()
                    upsert(record)
                    if cancelled {
                        lastNotice = l10n.sendCancelled
                        stoppedEarly = true
                        break
                    }
                    lastError = record.errorMessage
                    NotificationService.notify(title: L10n.current.sendFailedTitle, body: file.url.lastPathComponent)
                    if Self.isAcceptTimeout(error) {
                        stoppedEarly = true
                        break
                    }
                }
            }
            isSending = false
            sendSession = nil
            if stoppedEarly && !session.isCancelled {
                sendPhase = .idle
            } else if allSucceeded {
                if clearPending {
                    pendingFiles = []
                    pendingCameFromFolder = false
                }
                sendPhase = .completed
                lastSentSummary = SendCompletionSummary(
                    deviceName: device.name,
                    fileCount: succeededCount,
                    totalBytes: succeededBytes
                )
                let body: String
                if succeededCount == 1, let file = files.first {
                    body = L10n.current.sentToDevice(file: file.url.lastPathComponent, device: device.name)
                } else {
                    body = L10n.current.sentFilesToDevice(count: succeededCount, device: device.name)
                }
                NotificationService.notify(title: L10n.current.sendCompletedTitle, body: body)
                try? await Task.sleep(nanoseconds: 1_400_000_000)
                if sendPhase == .completed {
                    sendPhase = .idle
                }
            } else {
                sendPhase = .idle
            }
        }
    }

    private func handleIncomingChat(_ packet: ChatPacket) {
        guard packet.senderId != deviceId else { return }
        if let recipientId = packet.recipientId, recipientId != deviceId {
            return
        }
        guard chatMessages.contains(where: { $0.id == packet.id }) == false else { return }
        let message = ChatMessage(
            id: packet.id,
            senderId: packet.senderId,
            senderName: packet.senderName,
            text: packet.text,
            sentAt: Date(timeIntervalSince1970: TimeInterval(packet.at) / 1000),
            isLocal: false,
            status: .sent,
            recipientId: packet.recipientId,
            recipientName: packet.isDirect ? deviceName : nil
        )
        appendChat(message)
        let viewingConversation = sidebar == .chat && selectedChatConversationId == message.conversationId
        if viewingConversation {
            markCurrentChatRead()
        } else {
            unreadChatByConversation[message.conversationId, default: 0] += 1
            refreshUnreadChatCount()
            let title = packet.isDirect ? l10n.privateChatNotificationTitle(packet.senderName) : packet.senderName
            NotificationService.notify(title: title, body: packet.text)
        }
    }

    private func switchChatConversation(_ peerId: String?) {
        chatDrafts[selectedChatConversationId] = chatDraft
        selectedChatPeerId = peerId
        chatDraft = chatDrafts[selectedChatConversationId] ?? ""
        sidebar = .chat
        markCurrentChatRead()
    }

    private func markCurrentChatRead() {
        unreadChatByConversation[selectedChatConversationId] = 0
        refreshUnreadChatCount()
    }

    private func refreshUnreadChatCount() {
        unreadChatCount = unreadChatByConversation.values.reduce(0, +)
    }

    private func appendChat(_ message: ChatMessage) {
        chatMessages.append(message)
        ChatStore.save(chatMessages)
    }

    private func updateChat(_ message: ChatMessage) {
        guard let index = chatMessages.firstIndex(where: { $0.id == message.id }) else { return }
        chatMessages[index] = message
        ChatStore.save(chatMessages)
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
        lastReceivedRecord = record
        NotificationService.notify(
            title: L10n.current.receiveCompletedTitle,
            body: L10n.current.receivedFromSender(file: file.fileName, sender: file.senderName),
            userInfo: ["path": file.savedURL.path],
            categoryIdentifier: NotificationService.receiveCategory
        )
    }

    private func updateTransferProgress(id: UUID, sent: Int64, bytesPerSecond: Double) {
        guard let index = transfers.firstIndex(where: { $0.id == id }) else { return }
        guard transfers[index].status == .transferring else { return }
        transfers[index].transferredBytes = sent
        transfers[index].bytesPerSecond = bytesPerSecond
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
        HistoryStore.save(transfers.filter { $0.status.isFinished })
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

    func requestLocalNetworkPermission() {
        guard LocalNetworkPermissionService.isRequired else { return }
        guard !isRequestingLocalNetworkPermission else { return }
        isRequestingLocalNetworkPermission = true
        localNetworkPermission = .requesting
        statusMessage = l10n.requestingLocalNetworkPermission

        Task {
            LocalNetworkPermissionService.triggerAlert()
            if servicesRunning {
                stopServices()
            }
            startServices()

            var granted = false
            for _ in 0..<40 {
                try? await Task.sleep(nanoseconds: 700_000_000)
                let status = await LocalNetworkPermissionService.probe()
                applyLocalNetworkPermission(status)
                if status == .granted || status == .notRequired {
                    granted = true
                    break
                }
            }

            isRequestingLocalNetworkPermission = false
            if granted {
                localNetworkPermission = .granted
                if hasNetwork {
                    statusMessage = l10n.listening
                }
            } else {
                localNetworkPermission = .denied
                statusMessage = l10n.localNetworkPermissionDeniedHint
                LocalNetworkPermissionService.openSystemSettings()
            }
        }
    }

    func openLocalNetworkSettings() {
        LocalNetworkPermissionService.openSystemSettings()
    }

    func refreshLocalNetworkPermission() async {
        guard LocalNetworkPermissionService.isRequired else {
            applyLocalNetworkPermission(.notRequired)
            return
        }
        guard hasNetwork else { return }
        if isRequestingLocalNetworkPermission { return }
        let status = await LocalNetworkPermissionService.probe()
        applyLocalNetworkPermission(status)
    }

    private func applyLocalNetworkPermission(_ status: LocalNetworkPermissionStatus) {
        let previous = localNetworkPermission
        if isRequestingLocalNetworkPermission, status != .granted, status != .notRequired {
            return
        }
        if status == .denied,
           previous == .unknown,
           Date().timeIntervalSince(permissionMonitorStartedAt) < 12 {
            return
        }
        localNetworkPermission = status
        if status == .denied {
            isDiscovering = false
            statusMessage = l10n.localNetworkPermissionDeniedHint
        } else if previous == .denied, status == .granted || status == .notRequired {
            if !servicesRunning {
                startServices()
            } else {
                stopServices()
                startServices()
            }
            if hasNetwork {
                statusMessage = isListening ? l10n.listening : l10n.startingServices
            }
        }
    }

    private func startLocalNetworkPermissionMonitor() {
        permissionMonitorTask?.cancel()
        permissionMonitorTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            while !Task.isCancelled {
                await self?.refreshLocalNetworkPermission()
                try? await Task.sleep(nanoseconds: 3_000_000_000)
            }
        }
    }

    private func observeAppActivation() {
        guard !didObserveAppActivation else { return }
        didObserveAppActivation = true
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshClipboardIfNeeded()
                await self?.refreshLocalNetworkPermission()
            }
        }
    }

    private func startPathMonitor() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                self?.hasNetwork = path.status == .satisfied
                if path.status != .satisfied {
                    self?.statusMessage = CopyText.noNetwork
                } else {
                    await self?.refreshLocalNetworkPermission()
                }
            }
        }
        pathMonitor.start(queue: DispatchQueue(label: "osbridge.path"))
    }

    private static func isCancelled(_ error: Error) -> Bool {
        if let osError = error as? OsbridgeError, case .cancelled = osError {
            return true
        }
        return false
    }

    private static func isAcceptTimeout(_ error: Error) -> Bool {
        if let osError = error as? OsbridgeError, case .acceptTimedOut = osError {
            return true
        }
        return false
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

    private static func mapDeleteError(_ error: Error) -> String {
        let nsError = error as NSError
        if nsError.domain == NSCocoaErrorDomain {
            if nsError.code == NSFileWriteNoPermissionError || nsError.code == NSFileReadNoPermissionError {
                return CopyText.noPermission
            }
            if nsError.code == NSFileNoSuchFileError || nsError.code == NSFileReadNoSuchFileError {
                return L10n.current.deleteLocalFileMissing
            }
        }
        return L10n.current.deleteLocalFileFailed
    }
}

private enum ChatDeliveryResult {
    case delivered
    case unsupported
    case failed
}

private enum UpdateStatusKind: Equatable {
    case checking
    case upToDate
    case failed
    case available(String)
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

final class NotificationResponseHandler: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationResponseHandler()
    var onOpenPath: ((String) -> Void)?

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let path = response.notification.request.content.userInfo["path"] as? String
        if let path, !path.isEmpty {
            onOpenPath?(path)
        }
        completionHandler()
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
