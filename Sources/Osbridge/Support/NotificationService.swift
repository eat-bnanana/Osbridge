import AppKit
import Foundation
import UserNotifications

enum NotificationService {
    static let receiveCategory = "osbridge.receive.completed"
    static let openFolderAction = "osbridge.receive.openFolder"

    static func requestPermission() {
        let openFolder = UNNotificationAction(
            identifier: openFolderAction,
            title: L10n.current.showInFinder,
            options: [.foreground]
        )
        let category = UNNotificationCategory(
            identifier: receiveCategory,
            actions: [openFolder],
            intentIdentifiers: [],
            options: []
        )
        UNUserNotificationCenter.current().setNotificationCategories([category])
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func notify(
        title: String,
        body: String,
        userInfo: [String: String] = [:],
        categoryIdentifier: String? = nil
    ) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = userInfo
        if let categoryIdentifier {
            content.categoryIdentifier = categoryIdentifier
        }
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            if settings.authorizationStatus == .denied {
                DispatchQueue.main.async {
                    NSSound(named: "Glass")?.play()
                }
                return
            }
            let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            UNUserNotificationCenter.current().add(request)
        }
    }
}
