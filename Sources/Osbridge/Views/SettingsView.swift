import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var draftName = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                settingsCard(title: model.l10n.deviceNameSection) {
                    Text(model.l10n.deviceNameHint)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                    HStack {
                        OsbridgeMarkView(size: 36)
                        TextField(model.l10n.deviceNamePlaceholder, text: $draftName)
                            .textFieldStyle(.roundedBorder)
                            .foregroundStyle(Theme.textPrimary)
                        Button(model.l10n.save) { model.updateDeviceName(draftName) }
                            .buttonStyle(PrimaryButtonStyle())
                    }
                }

                settingsCard(title: model.l10n.appearanceSection) {
                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(model.l10n.appearanceTitle)
                                .font(.system(size: 13, weight: .medium))
                            Text(model.l10n.appearanceHint)
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.textSecondary)
                        }
                        segmentedPicker(AppAppearance.allCases, selected: model.appearance, title: { $0.title }) { appearance in
                            model.setAppearance(appearance)
                        }
                    }
                }

                settingsCard(title: model.l10n.languageSection) {
                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(model.l10n.languageTitle)
                                .font(.system(size: 13, weight: .medium))
                            Text(model.l10n.languageHint)
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.textSecondary)
                        }
                        segmentedPicker(AppLanguage.allCases, selected: model.language, title: languageTitle) { language in
                            model.setLanguage(language)
                        }
                    }
                }

                if LocalNetworkPermissionService.isRequired {
                    settingsCard(title: model.l10n.localNetworkSection) {
                        Text(model.l10n.localNetworkPermissionHint)
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.textSecondary)
                        labeled(model.l10n.localNetworkSection, model.localNetworkPermissionStatusText)
                        Text(model.needsLocalNetworkPermission ? model.l10n.localNetworkPermissionDeniedHint : model.l10n.localNetworkSettingsHint)
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.textSecondary)
                        HStack {
                            Button(model.isRequestingLocalNetworkPermission ? model.l10n.requestingLocalNetworkPermission : (model.needsLocalNetworkPermission ? model.l10n.requestLocalNetworkPermissionAgain : model.l10n.requestLocalNetworkPermission)) {
                                model.requestLocalNetworkPermission()
                            }
                            .buttonStyle(PrimaryButtonStyle())
                            .disabled(model.isRequestingLocalNetworkPermission)
                            Button(model.l10n.openLocalNetworkSettings) {
                                model.openLocalNetworkSettings()
                            }
                            .buttonStyle(SecondaryButtonStyle())
                        }
                    }
                }

                settingsCard(title: model.l10n.saveLocationSection) {
                    labeled(model.l10n.currentPath, model.abbreviatedDownloadPath)
                    HStack {
                        Button(model.l10n.chooseFolder) { model.chooseDownloadDirectory() }
                            .buttonStyle(SecondaryButtonStyle())
                        Button(model.l10n.openFolder) { model.revealDownloads() }
                            .buttonStyle(SecondaryButtonStyle())
                    }
                }

                settingsCard(title: model.l10n.receiveSection) {
                    Toggle(model.l10n.autoReceive, isOn: Binding(
                        get: { model.autoReceiveFiles },
                        set: { model.setAutoReceive($0) }
                    ))
                    .toggleStyle(.switch)
                    Text(model.autoReceiveFiles ? model.l10n.autoReceiveOnHint : model.l10n.autoReceiveOffHint)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                }

                settingsCard(title: model.l10n.startupSection) {
                    Toggle(model.l10n.launchAtLogin, isOn: Binding(
                        get: { model.launchAtLogin },
                        set: { model.setLaunchAtLogin($0) }
                    ))
                    .toggleStyle(.switch)
                    Toggle(model.l10n.menuBarIcon, isOn: Binding(
                        get: { model.keepInMenuBar },
                        set: { model.setKeepInMenuBar($0) }
                    ))
                    .toggleStyle(.switch)
                    Text(model.l10n.menuBarHint)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                }

                settingsCard(title: model.l10n.aboutSection) {
                    labeled(model.l10n.version, OsbridgeProtocol.appVersion)
                    labeled(model.l10n.protocolVersion, OsbridgeProtocol.name)
                    HStack(spacing: 10) {
                        Button(model.isCheckingForUpdates ? model.l10n.checkingUpdates : model.l10n.checkForUpdates) {
                            model.checkForUpdates(presentResult: false)
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        .disabled(model.isCheckingForUpdates)

                        if model.isCheckingForUpdates {
                            ProgressView()
                                .controlSize(.small)
                        }

                        if let release = model.availableRelease,
                           AppVersion.isNewer(release.version, than: OsbridgeProtocol.appVersion) {
                            Button(model.l10n.download) { model.openLatestRelease() }
                                .buttonStyle(PrimaryButtonStyle())
                        }
                    }
                    if let status = model.updateStatusMessage {
                        Text(status)
                            .font(.system(size: 12))
                            .foregroundStyle(updateStatusColor)
                    }
                    Text(model.l10n.aboutDisclaimer)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .padding(28)
        }
        .background(Color.clear)
        .foregroundStyle(Theme.textPrimary)
        .onAppear { draftName = model.deviceName }
    }

    private var updateStatusColor: Color {
        if model.updateStatusMessage == CopyText.updateCheckFailed {
            return Theme.warning
        }
        if let release = model.availableRelease,
           AppVersion.isNewer(release.version, than: OsbridgeProtocol.appVersion) {
            return Theme.accentDark
        }
        return Theme.textSecondary
    }

    private func languageTitle(_ language: AppLanguage) -> String {
        switch language {
        case .system: return model.l10n.followSystem
        case .zhHans: return model.l10n.languageChinese
        case .english: return model.l10n.languageEnglish
        }
    }

    private func segmentedPicker<Item: Identifiable & Equatable>(
        _ items: [Item],
        selected: Item,
        title: @escaping (Item) -> String,
        action: @escaping (Item) -> Void
    ) -> some View {
        HStack(spacing: 4) {
            ForEach(items) { item in
                Button {
                    action(item)
                } label: {
                    Text(title(item))
                        .font(.system(size: 12, weight: selected == item ? .semibold : .medium))
                        .foregroundStyle(selected == item ? Theme.accentDark : Theme.textSecondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(
                            selected == item ? Theme.accentSoft : Color.clear,
                            in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.line.opacity(0.55), lineWidth: 1))
    }

    private func settingsCard(title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .osCard()
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 96, alignment: .leading)
            Text(value)
                .foregroundStyle(Theme.textPrimary)
            Spacer()
        }
        .font(.system(size: 13))
    }
}
