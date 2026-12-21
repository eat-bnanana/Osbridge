import SwiftUI

struct HistoryView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(model.l10n.historyHint)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                Button(model.l10n.openReceiveFolder) {
                    model.revealDownloads()
                }
                .buttonStyle(SecondaryButtonStyle())
                Button(model.l10n.clearHistory) {
                    model.showClearHistoryConfirm = true
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(model.transfers.filter { $0.status == .completed || $0.status == .failed }.isEmpty)
            }
            .padding(.horizontal, 28)
            .padding(.top, 8)

            if model.transfers.isEmpty {
                VStack(spacing: 12) {
                    FileTransferArt()
                    Text(model.l10n.noTransfersYet)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(model.transfers) { record in
                            TransferRow(record: record)
                        }
                    }
                    .padding(28)
                }
            }
        }
        .background(Color.clear)
        .foregroundStyle(Theme.textPrimary)
    }
}

struct TransferRow: View {
    @Environment(AppModel.self) private var model
    let record: TransferRecord
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: record.direction == .sending ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                    .foregroundStyle(record.direction == .sending ? Theme.accent : Theme.success)
                VStack(alignment: .leading, spacing: 2) {
                    Text(record.fileName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(record.localFileDeleted ? Theme.textSecondary : Theme.textPrimary)
                        .strikethrough(record.localFileDeleted)
                    Text(model.l10n.transferPeerLine(sending: record.direction == .sending, peer: record.peerName, size: FileOps.formatBytes(record.totalBytes)))
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                    Text(record.startedAt.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(model.l10n.locale)))
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text(record.status.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(statusColor)
                    if record.localFileDeleted {
                        Text(model.l10n.localFileDeleted)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.danger)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Theme.danger.opacity(0.12), in: Capsule())
                    }
                }
            }

            if record.status == .transferring {
                ProgressView(value: record.progress)
                    .tint(Theme.accent)
                HStack {
                    Text(record.speedText)
                    Spacer()
                    Text(record.remainingText)
                }
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)
            }

            if let error = record.errorMessage {
                Text(error)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.danger)
            }

            if !compact {
                HStack(spacing: 14) {
                    if record.status == .failed, record.direction == .sending {
                        Button(model.l10n.sendAgain) { model.retry(record) }
                            .buttonStyle(.plain)
                            .foregroundStyle(Theme.accentDark)
                    }
                    if !record.localFileDeleted, record.savedPath != nil || record.direction == .receiving {
                        Button(model.l10n.showInFinder) { model.openSavedFolder(for: record) }
                            .buttonStyle(.plain)
                            .foregroundStyle(Theme.accentDark)
                    }
                    if record.status == .completed || record.status == .failed {
                        Button(model.l10n.deleteRecord) { model.deleteRecord(record) }
                            .buttonStyle(.plain)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    if record.direction == .receiving, record.savedPath != nil, !record.localFileDeleted {
                        Button(model.l10n.deleteLocalFile) { model.requestDeleteLocalFile(record) }
                            .buttonStyle(.plain)
                            .foregroundStyle(Theme.danger)
                    }
                }
                .font(.system(size: 13, weight: .medium))
            }
        }
        .padding(14)
        .osCard()
    }

    private var statusColor: Color {
        switch record.status {
        case .queued: return Theme.warning
        case .transferring: return Theme.accent
        case .completed: return Theme.success
        case .failed: return Theme.danger
        }
    }
}
