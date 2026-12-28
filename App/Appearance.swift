import SwiftUI

/// Light or dark, chosen in Settings. Raw values are saved on the phone, so don't rename them.
enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: Self { self }

    var name: LocalizedStringKey {
        switch self {
        case .system: "auto"
        case .light: "light"
        case .dark: "dark"
        }
    }

    fileprivate var style: UIUserInterfaceStyle {
        switch self {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }
}

extension View {
    /// Applies to the whole window, so the keyboard and sheets match too.
    func appearance(_ appearance: Appearance) -> some View {
        background { WindowStyle(style: appearance.style).accessibilityHidden(true) }
    }
}

private struct WindowStyle: UIViewRepresentable {
    let style: UIUserInterfaceStyle

    func makeUIView(context: Context) -> StyleView { StyleView() }
    func updateUIView(_ view: StyleView, context: Context) { view.style = style }

    final class StyleView: UIView {
        var style = UIUserInterfaceStyle.unspecified { didSet { apply() } }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            apply()
        }

        private func apply() {
            guard let window, window.overrideUserInterfaceStyle != style else { return }
            window.overrideUserInterfaceStyle = style
        }
    }
}
