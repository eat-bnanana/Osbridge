import Foundation
import Testing
@testable import Osbridge

struct LocalizationTests {
    @Test func englishCopyIsAvailable() {
        let l10n = L10n(language: .english)
        #expect(l10n.overview == "Overview")
        #expect(l10n.sendFiles == "Send")
        #expect(l10n.settings == "Settings")
        #expect(l10n.checkForUpdates == "Check for Updates")
        #expect(l10n.nearbyDeviceCount(1) == "1 nearby device")
        #expect(l10n.nearbyDeviceCount(2) == "2 nearby devices")
        #expect(l10n.requestLocalNetworkPermissionAgain == "Request again")
        #expect(l10n.localNetworkSection == "Local network access")
        #expect(l10n.localFileDeleted == "Local file deleted")
        #expect(l10n.deleteLocalFileSucceeded == "The local file was deleted.")
        #expect(l10n.deleteLocalFileFailed == "Unable to delete the local file. Check permissions and try again.")
        #expect(l10n.sendClipboard == "Send clipboard")
        #expect(l10n.clipboardSection == "Clipboard")
        #expect(l10n.emptyClipboard == "The clipboard is empty. Copy text, an image, or files first.")
        #expect(l10n.chatRoom == "Chat")
        #expect(l10n.enterChatRoom == "Enter chat")
        #expect(l10n.sendChat == "Send")
        #expect(l10n.privateChat == "Direct")
        #expect(l10n.emojiPicker == "Emoji")
        #expect(l10n.showInFinder == "Show in Finder")
        #expect(l10n.receivedFileReady == "The file was saved. You can open its folder now.")
        #expect(l10n.cancelSending == "Cancel sending")
        #expect(l10n.waitingForAccept == "Waiting for accept")
        #expect(l10n.acceptTimedOut == "The other device did not accept in time. Sending stopped.")
        #expect(l10n.fileTooLarge("8 GB") == "A single file cannot exceed 8 GB. Split it and try again.")
        #expect(l10n.viewHistory == "View history")
        #expect(l10n.archiveRecommendedHint.contains("archive"))
    }

    @Test func chineseCopyIsAvailable() {
        let l10n = L10n(language: .zhHans)
        #expect(l10n.overview == "概览")
        #expect(l10n.sendFiles == "发送文件")
        #expect(l10n.settings == "设置")
        #expect(l10n.languageChinese == "中文")
        #expect(l10n.languageEnglish == "English")
        #expect(l10n.requestLocalNetworkPermissionAgain == "重新申请权限")
        #expect(l10n.openLocalNetworkSettings == "打开系统设置")
        #expect(l10n.localFileDeleted == "本地文件已删除")
        #expect(l10n.deleteLocalFileSucceeded == "本地文件已删除。")
        #expect(l10n.deleteLocalFileMissing == "本地文件已不存在。")
        #expect(l10n.sendClipboard == "发送剪切板")
        #expect(l10n.clipboardEmpty == "剪切板为空")
        #expect(l10n.emptyClipboard == "剪切板是空的，请先复制文本、图片或文件。")
        #expect(l10n.chatRoom == "聊天室")
        #expect(l10n.enterChatRoom == "进入聊天室")
        #expect(l10n.chatPlaceholder == "输入消息，按回车发送")
        #expect(l10n.privateChat == "私聊")
        #expect(l10n.emojiPicker == "表情")
        #expect(l10n.showInFinder == "打开所在文件夹")
        #expect(l10n.receivedFileReady == "文件已保存，可以直接打开所在文件夹。")
        #expect(l10n.cancelSending == "取消发送")
        #expect(l10n.waitingForAccept == "等待对方接收")
        #expect(l10n.acceptTimedOut == "对方长时间未接收，发送已停止。")
        #expect(l10n.fileTooLarge("8 GB") == "单个文件不能超过 8 GB，请拆分后再发送。")
        #expect(l10n.viewHistory == "查看记录")
        #expect(l10n.fileSizeLimitHint.contains("压缩包"))
    }

    @Test func languagePreferenceResolvesExplicitChoices() {
        #expect(AppLanguage.english.resolved == .english)
        #expect(AppLanguage.zhHans.resolved == .zhHans)
    }

    @Test func languageStoreSwitchesRuntimeCopy() {
        let previous = LanguageStore.currentPreference
        LanguageStore.setPreference(.english)
        #expect(L10n.current.overview == "Overview")
        #expect(CopyText.updateUpToDate == "You're up to date")
        LanguageStore.setPreference(.zhHans)
        #expect(L10n.current.overview == "概览")
        #expect(CopyText.updateUpToDate == "当前已是最新版本")
        LanguageStore.setPreference(previous)
    }
}
