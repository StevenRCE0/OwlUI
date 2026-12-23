import SwiftUI
import WebbUI

@main
struct OwlUIDemoApp: App {
    @State private var notifications = WebbNotificationCentre()

    var body: some Scene {
        WindowGroup {
            NotificationBarDemo()
                #if os(iOS)
                .webbNotificationBar(notifications)
                #else
                .environment(notifications)
                #endif
        }
    }
}
