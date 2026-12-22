import AppKit
import SwiftUI

struct OsbridgeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel()

    var body: some Scene {
        Window("Osbridge", id: "main") {
            ContentView()
                .environment(model)
                .environment(\.resolvedLanguage, model.resolvedLanguage)
                .environment(\.locale, model.l10n.locale)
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
            CommandMenu(model.l10n.transferMenu) {
                Button(model.l10n.chooseFilesToSend) {
                    model.chooseFilesAndSend()
                }
                .keyboardShortcut("o", modifiers: [.command])

                Button(model.l10n.sendClipboardMenu) {
                    model.sendClipboard()
                }
                .keyboardShortcut("v", modifiers: [.command, .option])

                Button(model.l10n.openReceiveFolder) {
                    model.revealDownloads()
                }
                .keyboardShortcut("d", modifiers: [.command, .shift])

                Button(model.l10n.cancelSending) {
                    model.cancelSend()
                }
                .keyboardShortcut(".", modifiers: [.command])
                .disabled(model.sendPhase != .sending)
            }
            CommandGroup(after: .appInfo) {
                Button(model.l10n.checkForUpdatesMenu) {
                    model.checkForUpdates()
                }
            }
            CommandGroup(replacing: .help) {
                Button(model.l10n.osbridgeHelp) {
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
                .environment(\.resolvedLanguage, model.resolvedLanguage)
                .environment(\.locale, model.l10n.locale)
                .id(model.resolvedLanguage)
                .frame(width: 560, height: 640)
        }
    }
}

struct MenuBarMenu: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(model.l10n.openOsbridge) {
            openWindow(id: "main")
            model.startServices()
            NSApp.activate(ignoringOtherApps: true)
        }
        Button(model.l10n.sendFilesMenu) {
            openWindow(id: "main")
            model.startServices()
            model.chooseFilesAndSend()
        }
        Button(model.l10n.sendClipboardMenu) {
            openWindow(id: "main")
            model.startServices()
            model.sendClipboard()
        }
        Button(model.l10n.openReceiveFolder) {
            model.revealDownloads()
        }
        Button(model.l10n.checkForUpdatesMenu) {
            model.checkForUpdates()
        }
        Divider()
        Text(model.networkStatus.title)
        Divider()
        Button(model.l10n.quitOsbridge) {
            NSApp.terminate(nil)
        }
    }
}
