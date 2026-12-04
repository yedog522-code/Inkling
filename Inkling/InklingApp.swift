import SwiftData
import SwiftUI
import UIKit

@main
struct InklingApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            CaptureView()
                .environment(SettingsStore.shared)
        }
        .modelContainer(AppModel.container)
    }
}
