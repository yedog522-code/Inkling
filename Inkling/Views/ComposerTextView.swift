import SwiftUI
import UIKit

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
        view.accessibilityHint = "长按开始语音输入，松手结束"
        return view
    }

    func updateUIView(_ uiView: ComposerUITextView, context: Context) {
        context.coordinator.text = $text
        if uiView.text != text {
            uiView.text = text
        }
        uiView.textColor = .label
        uiView.isRecording = isRecording
        uiView.onHoldBegan = onHoldBegan
        uiView.onHoldEnded = onHoldEnded
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var text: Binding<String>

        init(text: Binding<String>) {
            self.text = text
        }

        func textViewDidChange(_ textView: UITextView) {
            text.wrappedValue = textView.text
        }
    }
}

final class ComposerUITextView: UITextView, UIGestureRecognizerDelegate {
    var onHoldBegan: () -> Void = {}
    var onHoldEnded: () -> Void = {}
    var isRecording = false {
        didSet {
            if isRecording != oldValue {
                isEditable = !isRecording
            }
        }
    }

    private let hold: UILongPressGestureRecognizer = {
        let gesture = UILongPressGestureRecognizer()
        gesture.minimumPressDuration = 0.4
        gesture.cancelsTouchesInView = false
        return gesture
    }()
    private var holdDidBegin = false
    private var didRequireSystemHoldToFail = false

    override init(frame: CGRect, textContainer: NSTextContainer?) {
        super.init(frame: frame, textContainer: textContainer)
        backgroundColor = .clear
        font = .preferredFont(forTextStyle: .body)
        adjustsFontForContentSizeCategory = true
        textContainerInset = UIEdgeInsets(top: 8, left: 4, bottom: 8, right: 4)
        hold.addTarget(self, action: #selector(holdChanged(_:)))
        hold.delegate = self
        addGestureRecognizer(hold)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard !didRequireSystemHoldToFail else { return }
        let systemHolds = (gestureRecognizers ?? []).filter { gesture in
            gesture !== hold && gesture is UILongPressGestureRecognizer
        }
        guard !systemHolds.isEmpty else { return }
        didRequireSystemHoldToFail = true
        for gesture in systemHolds {
            gesture.require(toFail: hold)
        }
    }

    @objc private func holdChanged(_ gesture: UILongPressGestureRecognizer) {
        switch gesture.state {
        case .began:
            holdDidBegin = true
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
