import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var draftName = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                settingsCard(title: "本机名称") {
                    Text("其他设备会看到这个名称。")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                    HStack {
                        OsbridgeMarkView(size: 36)
                        TextField("设备名称", text: $draftName)
                            .textFieldStyle(.roundedBorder)
                            .foregroundStyle(Theme.textPrimary)
                        Button("保存") { model.updateDeviceName(draftName) }
                            .buttonStyle(PrimaryButtonStyle())
                    }
                }

                settingsCard(title: "外观") {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("界面外观")
                                .font(.system(size: 13, weight: .medium))
                            Text("选择跟随系统，或固定使用浅色 / 深色模式。")
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.textSecondary)
                        }
                        Spacer()
                        HStack(spacing: 4) {
                            ForEach(AppAppearance.allCases) { appearance in
                                Button {
                                    model.setAppearance(appearance)
                                } label: {
                                    Text(appearance.title)
                                        .font(.system(size: 12, weight: model.appearance == appearance ? .semibold : .medium))
                                        .foregroundStyle(model.appearance == appearance ? Theme.accentDark : Theme.textSecondary)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 6)
                                        .background(
                                            model.appearance == appearance ? Theme.accentSoft : Color.clear,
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
                }

                settingsCard(title: "文件保存位置") {
                    labeled("当前路径", model.abbreviatedDownloadPath)
                    HStack {
                        Button("选择文件夹…") { model.chooseDownloadDirectory() }
                            .buttonStyle(SecondaryButtonStyle())
                        Button("打开文件夹") { model.revealDownloads() }
                            .buttonStyle(SecondaryButtonStyle())
                    }
                }

                settingsCard(title: "接收偏好") {
                    Toggle("自动接收文件", isOn: Binding(
                        get: { model.autoReceiveFiles },
                        set: { model.setAutoReceive($0) }
                    ))
                    .toggleStyle(.switch)
                    Text(model.autoReceiveFiles ? "开启后自动接收来自已发现设备的文件。" : "关闭后每次接收都需要确认。")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                }

                settingsCard(title: "启动与菜单栏") {
                    Toggle("启动时打开", isOn: Binding(
                        get: { model.launchAtLogin },
                        set: { model.setLaunchAtLogin($0) }
                    ))
                    .toggleStyle(.switch)
                    Toggle("菜单栏图标", isOn: Binding(
                        get: { model.keepInMenuBar },
                        set: { model.setKeepInMenuBar($0) }
                    ))
                    .toggleStyle(.switch)
                    Text("开启菜单栏图标后，关闭主窗口时应用会继续在菜单栏运行。")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                }

                settingsCard(title: "关于 Osbridge") {
                    labeled("版本", OsbridgeProtocol.appVersion)
                    labeled("协议版本", OsbridgeProtocol.name)
                    Text("Osbridge 在局域网内直接传输文件。本软件按现状提供，不附带任何明示或暗示担保。")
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
                .frame(width: 72, alignment: .leading)
            Text(value)
                .foregroundStyle(Theme.textPrimary)
            Spacer()
        }
        .font(.system(size: 13))
    }
}
