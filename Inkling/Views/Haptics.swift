import UIKit

enum Haptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private static let selection = UISelectionFeedbackGenerator()
    private static let notice = UINotificationFeedbackGenerator()

    static func prepare() {
        light.prepare()
        heavy.prepare()
        selection.prepare()
        notice.prepare()
    }

    static func tap() {
        light.impactOccurred()
        light.prepare()
    }

    /// 录音会话会掐掉刚响起的震动，所以在识别真正开始之后再触发。
    static func voice() {
        heavy.impactOccurred(intensity: 1)
        heavy.prepare()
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
