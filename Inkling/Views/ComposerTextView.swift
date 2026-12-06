import SwiftUI
import UIKit

enum ComposerFont {
    static func serif(_ style: UIFont.TextStyle) -> UIFont {
        let base = UIFont.preferredFont(forTextStyle: style)
        guard let descriptor = base.fontDescriptor.withDesign(.serif) else { return base }
        let font = UIFont(descriptor: descriptor, size: base.pointSize)
        return UIFontMetrics(forTextStyle: style).scaledFont(for: font)
    }
}

struct ComposerTextView: UIViewRepresentable {
    @Binding var text: String
    var isRecording: Bool
    var onHoldBegan: () -> Void
    var onHoldEnded: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    func makeUIView(context: Context) -> ComposerUITextView {
        let view = ComposerUITextView()
        view.delegate = context.coordinator
        view.accessibilityHint = "按住说话，松手结束"
        return view
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: ComposerUITextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 1 else { return nil }
        return CGSize(width: width, height: 132)
    }

    func updateUIView(_ uiView: ComposerUITextView, context: Context) {
        context.coordinator.text = $text
        // 组字期间回写 text 会清掉拼音标记，光标就叠到已打出的字上。
        if uiView.markedTextRange == nil, uiView.text != text {
            uiView.text = text
        }
        uiView.isRecording = isRecording
        uiView.onHoldBegan = onHoldBegan
        uiView.onHoldEnded = onHoldEnded
        uiView.refreshChrome()
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var text: Binding<String>

        init(text: Binding<String>) {
            self.text = text
        }

        func textViewDidChange(_ textView: UITextView) {
            text.wrappedValue = textView.text
            (textView as? ComposerUITextView)?.refreshChrome()
        }
    }
}

final class ComposerUITextView: UITextView, UIGestureRecognizerDelegate {
    var onHoldBegan: () -> Void = {}
    var onHoldEnded: () -> Void = {}
    var isRecording = false

    private let hold: UILongPressGestureRecognizer = {
        let gesture = UILongPressGestureRecognizer()
        gesture.minimumPressDuration = 0.4
        gesture.cancelsTouchesInView = false
        return gesture
    }()
    private var holdDidBegin = false

    private let placeholderLabel: UILabel = {
        let label = UILabel()
        label.text = "想到什么，就写在这里。"
        label.isUserInteractionEnabled = false
        label.isAccessibilityElement = false
        label.backgroundColor = .clear
        label.numberOfLines = 1
        return label
    }()

    override init(frame: CGRect, textContainer incoming: NSTextContainer?) {
        super.init(frame: frame, textContainer: incoming)
        backgroundColor = .clear
        adjustsFontForContentSizeCategory = true
        // 默认 lineFragmentPadding 是 5，光标会切进第一个字。占位和正文共用这里的边距。
        textContainer.lineFragmentPadding = 0
        textContainer.widthTracksTextView = true
        textContainerInset = UIEdgeInsets(top: 2, left: 2, bottom: 8, right: 2)
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        setContentHuggingPriority(.defaultLow, for: .horizontal)
        insertSubview(placeholderLabel, at: 0)
        applyTypography()
        hold.addTarget(self, action: #selector(holdChanged(_:)))
        hold.delegate = self
        addGestureRecognizer(hold)
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: ComposerUITextView, _: UITraitCollection) in
            view.applyTypography()
        }
        Haptics.prepare()
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: UIView.noIntrinsicMetric)
    }

    func refreshChrome() {
        if markedTextRange == nil {
            applyTypography()
        }
        positionPlaceholder()
    }

    private func positionPlaceholder() {
        let originX = textContainerInset.left + textContainer.lineFragmentPadding
        let width = max(0, bounds.width - originX - textContainerInset.right)
        let lineHeight = font?.lineHeight ?? placeholderLabel.font.lineHeight
        placeholderLabel.frame = CGRect(x: originX, y: textContainerInset.top, width: width, height: lineHeight)
        placeholderLabel.isHidden = isFirstResponder || isRecording || !text.isEmpty
        let holding = hold.state == .began || hold.state == .changed
        if text.isEmpty, contentOffset != .zero, !holding {
            contentOffset = .zero
        }
    }

    private func applyTypography() {
        let next = ComposerFont.serif(.title3)
        if font?.pointSize != next.pointSize || font?.fontName != next.fontName {
            font = next
        }
        textColor = Ink.inkUI
        tintColor = Ink.accentUI
        placeholderLabel.font = next
        placeholderLabel.textColor = UIColor { traits in
            Ink.inkSoftUI.resolvedColor(with: traits).withAlphaComponent(0.7)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    override func becomeFirstResponder() -> Bool {
        let accepted = super.becomeFirstResponder()
        positionPlaceholder()
        return accepted
    }

    override func resignFirstResponder() -> Bool {
        let accepted = super.resignFirstResponder()
        positionPlaceholder()
        return accepted
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        positionPlaceholder()
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool {
        // 键盘和滚动手势可以并存。文本框自己的长按（光标放大镜）不能把录音掐掉。
        gestureRecognizer === hold && other !== hold && !(other is UILongPressGestureRecognizer)
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldBeRequiredToFailBy other: UIGestureRecognizer
    ) -> Bool {
        gestureRecognizer === hold && other !== hold && other is UILongPressGestureRecognizer
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        Haptics.prepare()
    }

    @objc private func holdChanged(_ gesture: UILongPressGestureRecognizer) {
        switch gesture.state {
        case .began:
            holdDidBegin = true
            Haptics.prepare()
            onHoldBegan()
        case .ended, .cancelled:
            guard holdDidBegin else { return }
            holdDidBegin = false
            onHoldEnded()
        case .failed:
            holdDidBegin = false
        default:
            break
        }
    }
}
