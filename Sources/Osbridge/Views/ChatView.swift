import SwiftUI

struct ChatView: View {
    @Environment(AppModel.self) private var model
    @FocusState private var composerFocused: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            membersPanel
                .frame(width: 240)
            conversationPanel
        }
        .padding(28)
        .onAppear {
            model.unreadChatCount = 0
            composerFocused = true
        }
    }

    private var membersPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(model.l10n.chatMembers)
                .font(.system(size: 15, weight: .semibold))
            Text(model.l10n.chatMemberCount(model.onlineDevices.count + 1))
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)

            memberRow(name: model.deviceName, subtitle: model.l10n.chatYou, online: true, symbol: "laptopcomputer")

            if model.needsLocalNetworkPermission || model.localNetworkPermission == .requesting {
                LocalNetworkPermissionCard()
            } else if model.onlineDevices.isEmpty {
                Text(model.l10n.lookingForDevicesShort)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.top, 4)
            } else {
                ForEach(model.onlineDevices) { device in
                    memberRow(
                        name: device.name,
                        subtitle: device.platform.displayName,
                        online: device.isOnline,
                        symbol: device.platform.symbol
                    )
                }
            }
            Spacer()
        }
        .padding(16)
        .frame(maxHeight: .infinity, alignment: .top)
        .osCard()
    }

    private func memberRow(name: String, subtitle: String, online: Bool, symbol: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .foregroundStyle(Theme.accent)
                .frame(width: 32, height: 32)
                .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            Circle()
                .fill(online ? Theme.success : Theme.warning)
                .frame(width: 7, height: 7)
        }
        .padding(8)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var conversationPanel: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        if model.chatMessages.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(model.l10n.chatEmptyTitle)
                                    .font(.system(size: 15, weight: .semibold))
                                Text(model.l10n.chatEmptyHint)
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.textSecondary)
                            }
                            .padding(18)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            ForEach(model.chatMessages) { message in
                                ChatBubble(message: message)
                                    .id(message.id)
                            }
                        }
                    }
                    .padding(16)
                }
                .onChange(of: model.chatMessages.count) { _, _ in
                    if let last = model.chatMessages.last {
                        withAnimation(.easeOut(duration: 0.18)) {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
            }

            Divider().overlay(Theme.line.opacity(0.6))

            HStack(alignment: .bottom, spacing: 10) {
                TextField(model.l10n.chatPlaceholder, text: Binding(
                    get: { model.chatDraft },
                    set: { model.chatDraft = $0 }
                ), axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...4)
                .focused($composerFocused)
                .onSubmit {
                    model.sendChatMessage()
                }
                .onKeyPress(.return, phases: .down) { press in
                    if press.modifiers.contains(.shift) {
                        return .ignored
                    }
                    model.sendChatMessage()
                    return .handled
                }
                .padding(10)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Theme.line, lineWidth: 1)
                )

                Button(model.l10n.sendChat) {
                    model.sendChatMessage()
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(model.chatDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.isSendingChat)
                .keyboardShortcut(.return, modifiers: [.command])
            }
            .padding(16)
        }
        .osCard()
    }
}

private struct ChatBubble: View {
    @Environment(AppModel.self) private var model
    let message: ChatMessage

    var body: some View {
        HStack {
            if message.isLocal { Spacer(minLength: 80) }
            VStack(alignment: message.isLocal ? .trailing : .leading, spacing: 4) {
                Text(message.isLocal ? model.l10n.chatYou : message.senderName)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                Text(message.text)
                    .font(.system(size: 13))
                    .foregroundStyle(message.isLocal ? Color.white : Theme.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        message.isLocal ? Theme.accent : Theme.card,
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                HStack(spacing: 6) {
                    Text(message.sentAt.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(model.l10n.locale)))
                    if message.isLocal, message.status == .sending {
                        Text(model.l10n.chatSending)
                    } else if message.isLocal, message.status == .failed {
                        Text(model.l10n.chatFailed)
                            .foregroundStyle(Theme.danger)
                    }
                }
                .font(.system(size: 11))
                .foregroundStyle(Theme.textSecondary)
            }
            if !message.isLocal { Spacer(minLength: 80) }
        }
    }
}
