import SwiftData
import SwiftUI

@main
struct InklingApp: App {
    var body: some Scene {
        WindowGroup {
            Text("闪念")
                .font(.largeTitle)
        }
        .modelContainer(AppModel.container)
    }
}
