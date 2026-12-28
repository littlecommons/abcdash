import GameController
import SwiftUI

/// Brings up the system keyboard and reports every key press, without a text field. With no text
/// field there is nothing to paste into, autocorrect or predict.
struct KeyCatcher: UIViewRepresentable {
    let isActive: Bool
    /// Change this to ask for the keyboard again, in case something else took it away.
    let focusRequest: Int
    let onKey: (_ text: String, _ time: ContinuousClock.Instant, _ externalKeyboard: Bool) -> Void

    func makeUIView(context: Context) -> KeyView { KeyView() }

    func updateUIView(_ view: KeyView, context: Context) {
        view.onKey = onKey
        view.isActive = isActive
        // Changing focus in the middle of a SwiftUI update isn't safe, so wait for the next turn.
        Task { view.updateFocus() }
    }

    private static var isPreloaded = false

    /// Loads the system keyboard once, without showing it. The first load blocks the app for a moment,
    /// and without this that happens when the first game opens, with the tapped button stuck dimmed.
    static func preloadKeyboard() {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard !isPreloaded, let window = scenes.compactMap(\.keyWindow).first else { return }
        isPreloaded = true
        let view = KeyView()
        window.addSubview(view)
        UIView.performWithoutAnimation {
            view.becomeFirstResponder()
            view.resignFirstResponder()
        }
        view.removeFromSuperview()
    }

    final class KeyView: UIView, UIKeyInput {
        var onKey: (String, ContinuousClock.Instant, Bool) -> Void = { _, _, _ in }
        var isActive = false
        /// The last key press that came from a real keyboard. Keys on the screen don't report presses.
        private var hardwareKeyAt: ContinuousClock.Instant?

        override init(frame: CGRect) {
            super.init(frame: frame)
            // Asking once starts keyboard detection now, so it is ready before the first run.
            _ = GCKeyboard.coalesced
            // Game Center's own screens can live in another window. Take the keyboard back after them.
            NotificationCenter.default.addObserver(
                self, selector: #selector(windowBecameKey), name: UIWindow.didBecomeKeyNotification, object: nil
            )
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Not used") }

        @objc private func windowBecameKey(_ notification: Notification) {
            if notification.object as? UIWindow === window { updateFocus() }
        }

        override var canBecomeFirstResponder: Bool { true }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            updateFocus()
        }

        func updateFocus() {
            guard window != nil, isActive != isFirstResponder else { return }
            if isActive { becomeFirstResponder() } else { resignFirstResponder() }
        }

        // MARK: UIKeyInput

        var hasText: Bool { false }
        func deleteBackward() {}

        func insertText(_ text: String) {
            let now = ContinuousClock.now
            let fromHardware = hardwareKeyAt.map { now - $0 < .seconds(1) } ?? false
            onKey(text, now, fromHardware || GCKeyboard.coalesced != nil)
        }

        override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
            if presses.contains(where: { $0.key != nil }) { hardwareKeyAt = .now }
            super.pressesBegan(presses, with: event)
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
