import SwiftUI
import UIKit

enum Ink {
    static let paper = Color(uiColor: paperUI)
    static let card = Color(uiColor: cardUI)
    static let ink = Color(uiColor: inkUI)
    static let inkSoft = Color(uiColor: inkSoftUI)
    static let line = Color(uiColor: lineUI)
    static let accent = Color(uiColor: accentUI)
    static let onAccent = Color(uiColor: onAccentUI)
    static let warn = Color(uiColor: warnUI)

    static let paperUI = dynamic(light: rgb(0.980, 0.973, 0.949), dark: rgb(0.122, 0.118, 0.106))
    static let cardUI = dynamic(light: rgb(1.0, 0.992, 0.973), dark: rgb(0.176, 0.169, 0.153))
    static let inkUI = dynamic(light: rgb(0.086, 0.082, 0.075), dark: rgb(0.949, 0.933, 0.898))
    static let inkSoftUI = dynamic(light: rgb(0.38, 0.35, 0.31), dark: rgb(0.70, 0.66, 0.60))
    static let lineUI = dynamic(light: rgb(0.86, 0.83, 0.78), dark: rgb(0.30, 0.28, 0.25))
    static let accentUI = dynamic(light: rgb(0.788, 0.392, 0.259), dark: rgb(0.878, 0.549, 0.416))
    static let onAccentUI = dynamic(light: rgb(1.0, 0.973, 0.953), dark: rgb(0.122, 0.090, 0.075))
    static let warnUI = dynamic(light: rgb(0.64, 0.28, 0.22), dark: rgb(0.91, 0.62, 0.52))

    static func serif(_ style: Font.TextStyle) -> Font {
        .system(style, design: .serif)
    }

    private static func rgb(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat) -> UIColor {
        UIColor(red: red, green: green, blue: blue, alpha: 1)
    }

    private static func dynamic(light: UIColor, dark: UIColor) -> UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        }
    }
}
