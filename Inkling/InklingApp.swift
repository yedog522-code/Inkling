import SwiftData
import SwiftUI

@main
struct InklingApp: App {
    var body: some Scene {
        WindowGroup {
            CaptureView()
        }
        .modelContainer(AppModel.container)
    }
}
