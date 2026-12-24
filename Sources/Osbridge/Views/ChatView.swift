import AppKit
import SwiftUI

struct ChatView: View {
    @Environment(AppModel.self) private var model
    @FocusState private var composerFocused: Bool
    @State private var showEmojiPicker = false

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            conversationsPanel
                .frame(width: 240)
            conversationPanel
        }
        .padding(28)
        .onAppear {
            model.markChatVisible()
            composerFocused = true
        }
    }

    private var conversationsPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(model.l10n.chatConversations)
                .font(.system(size: 15, weight: .semibold))
            Text(model.l10n.chatMemberCount(model.onlineDevices.count + 1))
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)

            conversationRow(
                name: model.l10n.chatRoom,
                subtitle: model.l10n.broadcastChatHint,
                online: true,
                symbol: "bubble.left.and.bubble.right",
                selected: model.selectedChatPeerId == nil,
                unread: model.unreadCount(for: ChatConversation.broadcastId)
            ) {
                model.selectBroadcastChat()
            }

            if model.needsLocalNetworkPermission || model.localNetworkPermission == .requesting {
                LocalNetworkPermissionCard()
            } else if model.chatPeers.isEmpty {
                Text(model.l10n.lookingForDevicesShort)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.top, 4)
            } else {
                Text(model.l10n.privateChat)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.top, 4)
                ForEach(model.chatPeers) { device in
                    conversationRow(
                        name: device.name,
                        subtitle: device.isOnline ? device.platform.displayName : model.l10n.offline,
                        online: device.isOnline,
                        symbol: device.platform.symbol,
                        selected: model.selectedChatPeerId == device.id,
                        unread: model.unreadCount(for: device.id)
                    ) {
                        model.selectPrivateChat(device.id)
                    }
                }
            }
            Spacer()
        }
        .padding(16)
        .frame(maxHeight: .infinity, alignment: .top)
        .osCard()
    }

    private func conversationRow(
        name: String,
        subtitle: String,
        online: Bool,
        symbol: String,
        selected: Bool,
        unread: Int,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 32, height: 32)
                    .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }
                Spacer()
                if unread > 0 {
                    Text("\(unread)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.accentDark)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Theme.card, in: Capsule())
                }
                Circle()
                    .fill(online ? Theme.success : Theme.warning)
                    .frame(width: 7, height: 7)
            }
            .padding(8)
            .background(selected ? Theme.accent.opacity(0.13) : Theme.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(selected ? Theme.accent.opacity(0.28) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var conversationPanel: some View {
        VStack(spacing: 0) {
            conversationHeader
            Divider().overlay(Theme.line.opacity(0.6))
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        if model.visibleChatMessages.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(model.l10n.chatEmptyTitle)
                                    .font(.system(size: 15, weight: .semibold))
                                Text(model.selectedChatPeerId == nil ? model.l10n.chatEmptyHint : model.l10n.privateChatEmptyHint)
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.textSecondary)
                            }
                            .padding(18)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            ForEach(model.visibleChatMessages) { message in
                                ChatBubble(message: message)
                                    .id(message.id)
                            }
                        }
                    }
                    .padding(16)
                }
                .onChange(of: model.visibleChatMessages.count) { _, _ in
                    if let last = model.visibleChatMessages.last {
                        withAnimation(.easeOut(duration: 0.18)) {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
                .onChange(of: model.selectedChatConversationId) { _, _ in
                    if let last = model.visibleChatMessages.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }

            Divider().overlay(Theme.line.opacity(0.6))

            if model.selectedChatPeerId != nil, model.selectedChatPeer?.isOnline != true {
                Text(model.l10n.chatPeerOffline)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.warning)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
            }

            HStack(alignment: .bottom, spacing: 10) {
                Button {
                    showEmojiPicker.toggle()
                } label: {
                    Image(systemName: "face.smiling")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 36, height: 36)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Theme.line, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(model.l10n.emojiPicker)
                .popover(isPresented: $showEmojiPicker, arrowEdge: .top) {
                    EmojiPickerView { emoji in
                        model.insertChatEmoji(emoji)
                    } onMore: {
                        showEmojiPicker = false
                        NSApp.orderFrontCharacterPalette(nil)
                    }
                    .environment(model)
                }

                TextField(composerPlaceholder, text: Binding(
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
                .disabled(!model.canSendChat)
                .keyboardShortcut(.return, modifiers: [.command])
            }
            .padding(16)
        }
        .osCard()
    }

    private var conversationHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(headerTitle)
                    .font(.system(size: 15, weight: .semibold))
                Text(headerSubtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var headerTitle: String {
        if let peer = model.selectedChatPeer {
            return model.l10n.privateChatWith(peer.name)
        }
        if let peerId = model.selectedChatPeerId {
            return model.l10n.privateChatWith(peerId)
        }
        return model.l10n.chatRoom
    }

    private var headerSubtitle: String {
        if model.selectedChatPeerId == nil {
            return model.l10n.broadcastChatHint
        }
        if model.selectedChatPeer?.isOnline == true {
            return model.selectedChatPeer?.platform.displayName ?? model.l10n.online
        }
        return model.l10n.offline
    }

    private var composerPlaceholder: String {
        model.selectedChatPeerId == nil ? model.l10n.chatPlaceholder : model.l10n.privateChatPlaceholder
    }
}

private struct EmojiPickerView: View {
    @Environment(AppModel.self) private var model
    let onPick: (String) -> Void
    let onMore: () -> Void

    private let emojis = [
        "😀", "😃", "😄", "😁", "😆", "😅", "😂", "🤣",
        "😊", "😇", "🙂", "😉", "😍", "🥰", "😘", "😋",
        "😜", "🤪", "🤗", "🤔", "😏", "😌", "😴", "😷",
        "🥳", "😎", "🤓", "😕", "😮", "😢", "😭", "😤",
        "😡", "👍", "👎", "👏", "🙌", "🤝", "🙏", "💪",
        "❤️", "🧡", "💛", "💚", "💙", "💜", "💔", "💕",
        "✅", "❌", "⭐", "🔥", "🎉", "🎊", "✨", "💯"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(model.l10n.emojiPicker)
                .font(.system(size: 13, weight: .semibold))
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(32), spacing: 6), count: 8), spacing: 6) {
                ForEach(emojis, id: \.self) { emoji in
                    Button(emoji) {
                        onPick(emoji)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 20))
                    .frame(width: 32, height: 32)
                }
            }
            Button(model.l10n.moreEmoji, action: onMore)
                .buttonStyle(SecondaryButtonStyle())
        }
        .padding(14)
        .frame(width: 320)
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
                    .font(.system(size: isEmojiOnly ? 28 : 13))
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

    private var isEmojiOnly: Bool {
        let trimmed = message.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 8 else { return false }
        return trimmed.unicodeScalars.allSatisfy { scalar in
            scalar.properties.isEmojiPresentation || scalar.properties.isEmojiModifier || scalar.properties.isEmojiModifierBase || scalar.value == 0xFE0F || scalar.value == 0x200D
        }
    }
}
