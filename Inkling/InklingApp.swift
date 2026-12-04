import SwiftData
import SwiftUI

@main
struct InklingApp: App {
    var body: some Scene {
        WindowGroup {
            CaptureView()
                .environment(SettingsStore.shared)
        }
        .modelContainer(AppModel.container)
    }
}
