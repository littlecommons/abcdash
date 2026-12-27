import GameController
import SwiftUI

/// Brings up the system keyboard and reports every key press, without a text field. With no text
/// field there is nothing to paste into, autocorrect or predict.
struct KeyCatcher: UIViewRepresentable {
    let isActive: Bool
    let onKey: (_ text: String, _ time: ContinuousClock.Instant, _ externalKeyboard: Bool) -> Void

    func makeUIView(context: Context) -> KeyView { KeyView() }

    func updateUIView(_ view: KeyView, context: Context) {
        view.onKey = onKey
        view.isActive = isActive
    }

    final class KeyView: UIView, UIKeyInput {
        var onKey: (String, ContinuousClock.Instant, Bool) -> Void = { _, _, _ in }
        var isActive = false {
            didSet {
                guard isActive != oldValue else { return }
                // Changing focus in the middle of a SwiftUI update isn't safe, so wait for the next turn.
                Task { updateFocus() }
            }
        }

        override var canBecomeFirstResponder: Bool { true }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            updateFocus()
        }

        private func updateFocus() {
            guard window != nil else { return }
            if isActive { becomeFirstResponder() } else { resignFirstResponder() }
        }

        // MARK: UIKeyInput

        var hasText: Bool { false }
        func deleteBackward() {}

        func insertText(_ text: String) {
            onKey(text, .now, GCKeyboard.coalesced != nil)
        }

        // MARK: UITextInputTraits

        var keyboardType = UIKeyboardType.asciiCapable
        var autocapitalizationType = UITextAutocapitalizationType.none
        var autocorrectionType = UITextAutocorrectionType.no
        var spellCheckingType = UITextSpellCheckingType.no
        var smartQuotesType = UITextSmartQuotesType.no
        var smartDashesType = UITextSmartDashesType.no
        var smartInsertDeleteType = UITextSmartInsertDeleteType.no
        var inlinePredictionType = UITextInlinePredictionType.no
        var writingToolsBehavior = UIWritingToolsBehavior.none
    }
}
