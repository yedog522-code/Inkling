import UIKit

enum Haptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let selection = UISelectionFeedbackGenerator()
    private static let notice = UINotificationFeedbackGenerator()

    static func prepare() {
        light.prepare()
        medium.prepare()
        selection.prepare()
        notice.prepare()
    }

    static func tap() {
        light.impactOccurred()
        light.prepare()
    }

    static func press() {
        medium.impactOccurred(intensity: 0.9)
        medium.prepare()
    }

    static func selectionChanged() {
        selection.selectionChanged()
        selection.prepare()
    }

    static func success() {
        notice.notificationOccurred(.success)
    }

    static func warning() {
        notice.notificationOccurred(.warning)
    }
}
