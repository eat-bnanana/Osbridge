import SwiftUI

struct HistoryView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("发送和接收记录会保存在本机。")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                Button("打开接收文件夹") {
                    model.revealDownloads()
                }
                .buttonStyle(SecondaryButtonStyle())
                Button("清空记录") {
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
                    Text("还没有传输记录")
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
                        .foregroundStyle(Theme.textPrimary)
                    Text("\(record.direction == .sending ? "发送到" : "来自") \(record.peerName) · \(FileOps.formatBytes(record.totalBytes))")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                    Text(record.startedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                Text(record.status.title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(statusColor)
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
                        Button("重新发送") { model.retry(record) }
                            .buttonStyle(.plain)
                            .foregroundStyle(Theme.accentDark)
                    }
                    if record.savedPath != nil || record.direction == .receiving {
                        Button("打开所在文件夹") { model.openSavedFolder(for: record) }
                            .buttonStyle(.plain)
                            .foregroundStyle(Theme.accentDark)
                    }
                    if record.status == .completed || record.status == .failed {
                        Button("删除记录") { model.deleteRecord(record) }
                            .buttonStyle(.plain)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    if record.direction == .receiving, record.savedPath != nil {
                        Button("删除本地文件") { model.requestDeleteLocalFile(record) }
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
