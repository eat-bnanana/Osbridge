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
