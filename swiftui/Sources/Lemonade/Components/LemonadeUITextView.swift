import SwiftUI

#if canImport(UIKit)
import UIKit

/// Internal UIViewRepresentable wrapper around UITextView, backing ``LemonadeUi/TextArea``.
///
/// A UITextView rather than SwiftUI's `TextEditor`: on iOS 15 `TextEditor` paints its own opaque
/// background and has no placeholder, and `TextField(axis: .vertical)` needs iOS 16.
internal struct LemonadeUITextView: UIViewRepresentable {
    @Environment(\.lemonadeKeyboardType) private var keyboardType
    @Environment(\.lemonadeTextContentType) private var textContentType
    @Environment(\.lemonadeAutocapitalizationType) private var autocapitalizationType
    @Environment(\.lemonadeAutocorrectionType) private var autocorrectionType
    @Environment(\.lemonadeKeyboardDoneButton) private var showsDoneButton
    @Environment(\.lemonadeFieldAccessibilityLabel) private var accessibilityName
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @Binding var text: String
    @Binding var isFocused: Bool
    var isEnabled: Bool
    var textStyle: LemonadeTextStyle
    var textColor: Color
    var onTextChange: ((String) -> Void)?

    func makeUIView(context: Context) -> UITextView {
        let textView = LemonadeActivatableTextView()
        textView.delegate = context.coordinator
        textView.backgroundColor = .clear
        textView.textContainerInset = .zero
        textView.textContainer.lineFragmentPadding = 0
        textView.adjustsFontForContentSizeCategory = false

        // Fill whatever frame SwiftUI proposes instead of sizing to the text.
        textView.setContentHuggingPriority(.defaultLow, for: .horizontal)
        textView.setContentHuggingPriority(.defaultLow, for: .vertical)
        textView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        textView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)

        textView.attributedText = NSAttributedString(string: text, attributes: textAttributes)
        textView.typingAttributes = textAttributes
        return textView
    }

    func updateUIView(_ textView: UITextView, context: Context) {
        context.coordinator.parent = self
        applyAppearance(textView, coordinator: context.coordinator)
        syncInputTraits(textView)
        syncDoneButton(textView, coordinator: context.coordinator)

        // A change arriving on the binding carries no cursor position, so the caret lands at the end.
        // Assigning attributed text resets the typing attributes, so they are restored after it.
        if textView.text != text, textView.markedTextRange == nil {
            textView.attributedText = NSAttributedString(string: text, attributes: textAttributes)
            textView.typingAttributes = textAttributes
        }

        textView.scheduleFirstResponderUpdate(wantsFocus: isFocused)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    static func dismantleUIView(_ textView: UITextView, coordinator: Coordinator) {
        coordinator.removeFloatingDoneButton()
        coordinator.releaseKeyboardGuide()
    }

    /// Matches the line pitch of ``LemonadeUi/Text``, which the placeholder is drawn with.
    private var textAttributes: [NSAttributedString.Key: Any] {
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = textStyle.lineSpacing
        return [
            .font: textStyle.scaledUIFont(for: dynamicTypeSize),
            .foregroundColor: UIColor(textColor),
            .paragraphStyle: paragraphStyle,
        ]
    }

    private func applyAppearance(_ textView: UITextView, coordinator: Coordinator) {
        if textView.accessibilityLabel != accessibilityName {
            textView.accessibilityLabel = accessibilityName
        }
        if textView.isEditable != isEnabled {
            textView.isEditable = isEnabled
            textView.isSelectable = isEnabled
        }

        let font = textStyle.scaledUIFont(for: dynamicTypeSize)
        guard coordinator.appliedColor != textColor || coordinator.appliedFont != font else { return }
        // Restyling cancels an in-progress IME composition, so the change waits, unrecorded, for the
        // update that follows the composition.
        guard textView.markedTextRange == nil else { return }
        coordinator.appliedColor = textColor
        coordinator.appliedFont = font

        let color = UIColor(textColor)
        textView.tintColor = color
        textView.inputAccessoryView?.tintColor = color
        coordinator.floatingDoneButton?.tintColor = color
        let selection = textView.selectedRange
        textView.attributedText = NSAttributedString(string: textView.text ?? "", attributes: textAttributes)
        textView.selectedRange = selection
        textView.typingAttributes = textAttributes
    }

    private func syncDoneButton(_ textView: UITextView, coordinator: Coordinator) {
        if #available(iOS 26.0, *) {
            coordinator.syncFloatingDoneButton(for: textView)
            return
        }
        guard showsDoneButton != (textView.inputAccessoryView != nil) else { return }
        textView.inputAccessoryView = showsDoneButton ? doneToolbar(coordinator: coordinator) : nil
        textView.inputAccessoryView?.tintColor = UIColor(textColor)
        if textView.isFirstResponder {
            textView.reloadInputViews()
        }
    }

    private func doneToolbar(coordinator: Coordinator) -> UIView {
        let toolbar = UIToolbar()
        toolbar.items = [
            UIBarButtonItem(systemItem: .flexibleSpace),
            UIBarButtonItem(
                barButtonSystemItem: .done,
                target: coordinator,
                action: #selector(Coordinator.dismissKeyboard)
            ),
        ]
        toolbar.sizeToFit()
        return toolbar
    }

    private func syncInputTraits(_ textView: UITextView) {
        if textView.keyboardType != keyboardType {
            textView.keyboardType = keyboardType
            if textView.isFirstResponder {
                textView.reloadInputViews()
            }
        }
        if textView.textContentType != textContentType {
            textView.textContentType = textContentType
        }
        if textView.autocapitalizationType != autocapitalizationType {
            textView.autocapitalizationType = autocapitalizationType
        }
        if textView.autocorrectionType != autocorrectionType {
            textView.autocorrectionType = autocorrectionType
        }
    }

    /// Offsets from a view's laid-out position that keep it the same distance above the keyboard.
    private struct KeyboardMotion {
        let startOffset: CGFloat
        let endOffset: CGFloat
        let duration: TimeInterval
        let options: UIView.AnimationOptions

        init?(_ notification: Notification, in view: UIView) {
            guard let window = view.window,
                  let info = notification.userInfo,
                  let begin = info[UIResponder.keyboardFrameBeginUserInfoKey] as? CGRect,
                  let end = info[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return nil }
            UIView.performWithoutAnimation { window.layoutIfNeeded() }
            let restingBottom = view.center.y + view.bounds.height / 2
            let hiddenBottom = window.bounds.maxY + view.bounds.height
            func bottom(aboveKeyboard frame: CGRect) -> CGFloat {
                Self.onScreen(frame, in: window).map { $0.minY - LemonadeTheme.spaces.spacing200 } ?? hiddenBottom
            }
            startOffset = bottom(aboveKeyboard: begin) - restingBottom
            endOffset = bottom(aboveKeyboard: end) - restingBottom
            duration = info[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval ?? 0.25
            let curve = info[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt ?? 7
            options = UIView.AnimationOptions(rawValue: curve << 16)
        }

        /// A keyboard frame in window coordinates, or nil when the keyboard is off screen. An empty
        /// frame is the begin frame of a keyboard that was not on screen.
        static func onScreen(_ screenFrame: CGRect, in window: UIWindow) -> CGRect? {
            let frame = window.convert(screenFrame, from: window.screen.coordinateSpace)
            guard !screenFrame.isEmpty, frame.minY < window.bounds.maxY else { return nil }
            return frame
        }
    }

    /// Text areas share the root view's keyboard guide, so the first one to need undocked keyboards
    /// saves the app's setting and the last one to let go restores it.
    @MainActor
    private enum UndockedKeyboardFollowing {
        private static var holds: [ObjectIdentifier: (count: Int, original: Bool)] = [:]

        static func begin(_ guide: UIKeyboardLayoutGuide) {
            let key = ObjectIdentifier(guide)
            let hold = holds[key] ?? (0, guide.followsUndockedKeyboard)
            holds[key] = (hold.count + 1, hold.original)
            guide.followsUndockedKeyboard = true
        }

        static func end(_ guide: UIKeyboardLayoutGuide) {
            let key = ObjectIdentifier(guide)
            guard let hold = holds[key] else { return }
            if hold.count > 1 {
                holds[key] = (hold.count - 1, hold.original)
            } else {
                holds[key] = nil
                guide.followsUndockedKeyboard = hold.original
            }
        }
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: LemonadeUITextView
        var appliedColor: Color?
        var appliedFont: UIFont?
        private(set) var floatingDoneButton: UIButton?
        private var isHidingFloatingDoneButton = false
        private weak var keyboardGuide: UIKeyboardLayoutGuide?
        private var doneAboveKeyboard: NSLayoutConstraint?
        private var doneBelowKeyboard: NSLayoutConstraint?
        private weak var textView: UITextView?
        private weak var enclosingScrollView: UIScrollView?

        init(parent: LemonadeUITextView) {
            self.parent = parent
        }

        @objc func dismissKeyboard() {
            textView?.resignFirstResponder()
        }

        @available(iOS 26.0, *)
        func syncFloatingDoneButton(for textView: UITextView) {
            let wanted = wantsFloatingDoneButton(textView)
            guard wanted != (floatingDoneButton != nil) else { return }
            if wanted {
                addFloatingDoneButton(to: textView)
            } else {
                // Deferred so a resign's keyboardWillHide can slide the button out first.
                DispatchQueue.main.async { [weak self, weak textView] in
                    guard let self, !self.isHidingFloatingDoneButton,
                          !self.wantsFloatingDoneButton(textView) else { return }
                    self.removeFloatingDoneButton()
                }
            }
        }

        /// The guide keeps following undocked keyboards while the text area is on screen: switching it
        /// back on between focuses leaves it reporting a full-width frame for a floating keyboard.
        func releaseKeyboardGuide() {
            if let keyboardGuide { UndockedKeyboardFollowing.end(keyboardGuide) }
            keyboardGuide = nil
        }

        private func wantsFloatingDoneButton(_ textView: UITextView?) -> Bool {
            parent.showsDoneButton && textView?.isFirstResponder == true
        }

        @available(iOS 26.0, *)
        private func addFloatingDoneButton(to textView: UITextView) {
            guard let window = textView.window, let rootView = window.rootViewController?.view else { return }

            var configuration = UIButton.Configuration.prominentGlass()
            configuration.image = UIImage(systemName: "checkmark")
            let button = UIButton(
                configuration: configuration,
                primaryAction: UIAction { [weak self] _ in self?.dismissKeyboard() }
            )
            button.tintColor = UIColor(parent.textColor)
            button.accessibilityLabel = Bundle(for: UIButton.self)
                .localizedString(forKey: "Done", value: "Done", table: nil)
            button.translatesAutoresizingMaskIntoConstraints = false
            window.addSubview(button)
            let guide = rootView.keyboardLayoutGuide
            if keyboardGuide !== guide {
                releaseKeyboardGuide()
                keyboardGuide = guide
                UndockedKeyboardFollowing.begin(guide)
            }
            let trailingOnKeyboard = button.trailingAnchor.constraint(
                equalTo: guide.trailingAnchor,
                constant: -LemonadeTheme.spaces.spacing500
            )
            trailingOnKeyboard.priority = .defaultHigh

            NSLayoutConstraint.activate([
                button.widthAnchor.constraint(equalToConstant: LemonadeTheme.sizes.size1200),
                button.heightAnchor.constraint(equalToConstant: LemonadeTheme.sizes.size1200),
                trailingOnKeyboard,
                button.trailingAnchor.constraint(
                    lessThanOrEqualTo: window.safeAreaLayoutGuide.trailingAnchor,
                    constant: -LemonadeTheme.spaces.spacing500
                ),
            ])
            doneAboveKeyboard = button.bottomAnchor.constraint(
                equalTo: guide.topAnchor,
                constant: -LemonadeTheme.spaces.spacing200
            )
            doneBelowKeyboard = button.topAnchor.constraint(
                equalTo: guide.bottomAnchor,
                constant: LemonadeTheme.spaces.spacing200
            )
            floatingDoneButton = button
            placeFloatingDoneButton(keyboardTop: rootView.convert(guide.layoutFrame, to: window).minY)

            let keyboardIsUp = guide.layoutFrame.height > rootView.safeAreaInsets.bottom
            button.alpha = keyboardIsUp ? 1 : 0
            let center = NotificationCenter.default
            center.addObserver(
                self,
                selector: #selector(keyboardWillShowFloatingDone),
                name: UIResponder.keyboardWillShowNotification,
                object: nil
            )
            center.addObserver(
                self,
                selector: #selector(keyboardWillHideFloatingDone),
                name: UIResponder.keyboardWillHideNotification,
                object: nil
            )
            center.addObserver(
                self,
                selector: #selector(keyboardWillChangeFrameFloatingDone),
                name: UIResponder.keyboardWillChangeFrameNotification,
                object: nil
            )
            center.addObserver(
                self,
                selector: #selector(keyboardDidChangeFrameFloatingDone),
                name: UIResponder.keyboardDidChangeFrameNotification,
                object: nil
            )
            DispatchQueue.main.async { [weak self] in self?.revealOverUndockedKeyboard() }
        }

        func removeFloatingDoneButton() {
            let center = NotificationCenter.default
            center.removeObserver(self, name: UIResponder.keyboardWillShowNotification, object: nil)
            center.removeObserver(self, name: UIResponder.keyboardWillHideNotification, object: nil)
            center.removeObserver(self, name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
            center.removeObserver(self, name: UIResponder.keyboardDidChangeFrameNotification, object: nil)
            floatingDoneButton?.removeFromSuperview()
            floatingDoneButton = nil
            isHidingFloatingDoneButton = false
            doneAboveKeyboard = nil
            doneBelowKeyboard = nil
        }

        @available(iOS 26.0, *)
        @objc private func keyboardWillShowFloatingDone(_ notification: Notification) {
            guard let button = floatingDoneButton, !isHidingFloatingDoneButton else { return }
            if let window = button.window,
               let end = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect,
               let frame = KeyboardMotion.onScreen(end, in: window), frame.maxY >= window.bounds.maxY - 1 {
                placeFloatingDoneButton(keyboardTop: frame.minY)
            }
            slide(button, with: notification) {
                button.transform = .identity
                button.alpha = 1
            }
        }

        @available(iOS 26.0, *)
        @objc private func keyboardWillChangeFrameFloatingDone(_ notification: Notification) {
            guard let button = floatingDoneButton, !isHidingFloatingDoneButton, let window = button.window,
                  let end = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect,
                  let frame = KeyboardMotion.onScreen(end, in: window),
                  frame.maxY >= window.bounds.maxY - 1 else { return }
            placeFloatingDoneButton(keyboardTop: frame.minY)
        }

        @objc private func keyboardDidChangeFrameFloatingDone() {
            revealOverUndockedKeyboard()
        }

        /// A floating keyboard can post an empty frame when it appears, so its position is read from
        /// the layout guide, which follows it.
        private func revealOverUndockedKeyboard() {
            guard let button = floatingDoneButton, !isHidingFloatingDoneButton, let window = button.window,
                  let guide = keyboardGuide, let owner = guide.owningView else { return }
            let frame = owner.convert(guide.layoutFrame, to: window)
            guard frame.height > owner.safeAreaInsets.bottom, frame.maxY < window.bounds.maxY - 1 else { return }
            placeFloatingDoneButton(keyboardTop: frame.minY)
            button.transform = .identity
            button.alpha = 1
        }

        /// A floating keyboard dragged near the top leaves no room above it, so the button goes below.
        private func placeFloatingDoneButton(keyboardTop: CGFloat) {
            guard let button = floatingDoneButton, let window = button.window,
                  let above = doneAboveKeyboard, let below = doneBelowKeyboard else { return }
            let spaceAbove = keyboardTop - window.safeAreaInsets.top
            let fitsAbove = spaceAbove >= LemonadeTheme.sizes.size1200 + 2 * LemonadeTheme.spaces.spacing200
            guard above.isActive != fitsAbove || below.isActive == fitsAbove else { return }
            NSLayoutConstraint.deactivate([fitsAbove ? below : above])
            NSLayoutConstraint.activate([fitsAbove ? above : below])
        }

        @available(iOS 26.0, *)
        @objc private func keyboardWillHideFloatingDone(_ notification: Notification) {
            if let window = floatingDoneButton?.window,
               let end = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect,
               KeyboardMotion.onScreen(end, in: window) != nil {
                // Switching to a floating keyboard posts a hide whose end frame is still on screen.
                revealOverUndockedKeyboard()
                return
            }
            guard let button = floatingDoneButton else { return }
            isHidingFloatingDoneButton = true
            slide(button, with: notification) { [weak self] in
                guard let self else { return }
                self.removeFloatingDoneButton()
                if let textView = self.textView { self.syncFloatingDoneButton(for: textView) }
            }
        }

        /// The layout guide has already jumped to the keyboard's end frame, so a transform carries the
        /// button there from the keyboard's start frame.
        private func slide(_ button: UIButton, with notification: Notification, completion: @escaping () -> Void) {
            guard let motion = KeyboardMotion(notification, in: button) else { return completion() }
            // Keyboard notifications arrive inside the keyboard's animation.
            UIView.performWithoutAnimation {
                button.transform = CGAffineTransform(translationX: 0, y: motion.startOffset)
                button.alpha = 1
            }
            UIView.animate(withDuration: motion.duration, delay: 0, options: motion.options) {
                button.transform = CGAffineTransform(translationX: 0, y: motion.endOffset)
            } completion: { _ in
                completion()
            }
        }

        /// The page scroll view never brings a UITextView above the keyboard on its own: the text
        /// view scrolls internally to keep the caret on screen, which can leave the caret under the
        /// keyboard. So the enclosing scroll view is asked to reveal the box, then the caret.
        @objc private func keyboardDidShow() {
            guard let textView else { return }
            reveal(textView.bounds, of: textView)
        }

        private func revealCaret(of textView: UITextView) {
            guard let caret = textView.selectedTextRange?.end else { return }
            reveal(textView.caretRect(for: caret), of: textView)
        }

        private func reveal(_ rect: CGRect, of textView: UITextView) {
            guard let scrollView = enclosingScrollView else { return }
            let margin = LemonadeTheme.spaces.spacing400
            let target = textView.convert(rect, to: scrollView).insetBy(dx: 0, dy: -margin)
            scrollView.scrollRectToVisible(target, animated: true)
        }

        func textViewDidChange(_ textView: UITextView) {
            revealCaret(of: textView)
            let newText = textView.text ?? ""
            guard newText != parent.text else { return }
            parent.text = newText
            parent.onTextChange?(newText)
        }

        func textViewDidBeginEditing(_ textView: UITextView) {
            self.textView = textView
            var ancestor = textView.superview
            while let view = ancestor, !(view is UIScrollView) {
                ancestor = view.superview
            }
            enclosingScrollView = ancestor as? UIScrollView
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(keyboardDidShow),
                name: UIResponder.keyboardDidShowNotification,
                object: nil
            )
            // The keyboard may already be up when focus moves here from another field, in which
            // case keyboardDidShow never fires.
            DispatchQueue.main.async { [weak self, weak textView] in
                guard let self, let textView else { return }
                self.reveal(textView.bounds, of: textView)
            }
            if #available(iOS 26.0, *) { syncFloatingDoneButton(for: textView) }
            if !parent.isFocused { parent.isFocused = true }
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            NotificationCenter.default.removeObserver(
                self,
                name: UIResponder.keyboardDidShowNotification,
                object: nil
            )
            if #available(iOS 26.0, *) { syncFloatingDoneButton(for: textView) }
            if parent.isFocused { parent.isFocused = false }
        }
    }
}

/// Hosted in SwiftUI, a UITextView answers VoiceOver's double-tap with `false` and the fallback
/// tap never reaches it, so editing never starts.
final class LemonadeActivatableTextView: UITextView {
    override func accessibilityActivate() -> Bool {
        guard isEditable else { return super.accessibilityActivate() }
        becomeFirstResponder()
        return true
    }
}
#endif
