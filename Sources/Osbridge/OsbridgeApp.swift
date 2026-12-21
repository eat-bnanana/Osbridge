import AppKit
import SwiftUI

struct OsbridgeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel()

    var body: some Scene {
        Window("Osbridge", id: "main") {
            ContentView()
                .environment(model)
                .frame(minWidth: 900, minHeight: 620)
                .onAppear {
                    if let icon = ResourceImage.nsImage("AppIcon") {
                        NSApp.applicationIconImage = icon
                    }
                    model.start()
                }
        }
        .defaultSize(width: 1120, height: 720)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("传输") {
                Button("选择文件发送…") {
                    model.chooseFilesAndSend()
                }
                .keyboardShortcut("o", modifiers: [.command])

                Button("打开接收文件夹") {
                    model.revealDownloads()
                }
                .keyboardShortcut("d", modifiers: [.command, .shift])
            }
            CommandGroup(replacing: .help) {
                Button("Osbridge 使用说明") {
                    model.showHelp = true
                }
            }
        }

        MenuBarExtra("Osbridge", systemImage: "arrow.left.arrow.right", isInserted: Binding(
            get: { model.keepInMenuBar },
            set: { model.setKeepInMenuBar($0) }
        )) {
            MenuBarMenu()
                .environment(model)
        }

        Settings {
            SettingsView()
                .environment(model)
                .frame(width: 560, height: 480)
        }
    }
}

struct MenuBarMenu: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("打开 Osbridge") {
            openWindow(id: "main")
            model.startServices()
            NSApp.activate(ignoringOtherApps: true)
        }
        Button("发送文件…") {
            openWindow(id: "main")
            model.startServices()
            model.chooseFilesAndSend()
        }
        Button("打开接收文件夹") {
            model.revealDownloads()
        }
        Divider()
        Text(model.networkStatus.rawValue)
        Divider()
        Button("退出 Osbridge") {
            NSApp.terminate(nil)
        }
    }
}
