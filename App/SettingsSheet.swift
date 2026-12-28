import SwiftUI

enum AppIcon: String, CaseIterable, Identifiable {
    case main = "AppIcon"
    case retroDark = "RetroDark"
    case retroLight = "RetroLight"
    case slicedDark = "SlicedDark"
    case slicedLight = "SlicedLight"

    var id: Self { self }

    var name: LocalizedStringKey {
        switch self {
        case .main: "cursor"
        case .retroDark: "retro dark"
        case .retroLight: "retro light"
        case .slicedDark: "sliced dark"
        case .slicedLight: "sliced light"
        }
    }

    var preview: ImageResource {
        switch self {
        case .main: .appIconPreview
        case .retroDark: .retroDarkPreview
        case .retroLight: .retroLightPreview
        case .slicedDark: .slicedDarkPreview
        case .slicedLight: .slicedLightPreview
        }
    }

    /// The one on the Home Screen now. iOS remembers it, so the app doesn't save it.
    static var current: AppIcon {
        UIApplication.shared.alternateIconName.flatMap(AppIcon.init) ?? .main
    }
}

struct SettingsSheet: View {
    @Binding var appearance: Appearance
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    VStack(alignment: .leading, spacing: 12) {
                        heading("appearance")
                        Picker("Appearance", selection: $appearance) {
                            ForEach(Appearance.allCases) { Text($0.name).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        heading("app icon")
                        IconPicker()
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        heading("contact")
                        Link(destination: URL(string: "mailto:abcdash@littlecommons.org")!) {
                            Text(verbatim: "abcdash@littlecommons.org")
                                .frame(minHeight: 44)
                                .contentShape(.rect)
                        }
                        .foregroundStyle(.accent)
                        .accessibilityHint("Writes an email")
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        heading("source code")
                        Link(destination: URL(string: "https://github.com/littlecommons/abcdash")!) {
                            Label("view on GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                                .frame(minHeight: 44)
                                .contentShape(.rect)
                        }
                        .foregroundStyle(.accent)
                        .accessibilityHint("Opens the browser")
                    }
                }
                .padding(20)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .foregroundStyle(.ink)
            .background(.canvas)
            .navigationTitle("settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("done") { dismiss() } }
            }
        }
        .tint(.accent)
    }

    private func heading(_ name: LocalizedStringKey) -> some View {
        Text(name).font(.headline).accessibilityAddTraits(.isHeader)
    }
}

private struct IconPicker: View {
    @State private var selected = AppIcon.current
    @State private var isChanging = false
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 12)], spacing: 20) {
                ForEach(AppIcon.allCases) { icon in
                    Button { choose(icon) } label: { IconTile(icon: icon, isSelected: icon == selected) }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(icon == selected ? .isSelected : [])
                }
            }
            Text("cursor changes with your iPhone’s light and dark icons. the others always look the same.")
                .font(.footnote)
                .foregroundStyle(.quiet)
        }
        .alert("couldn’t change the icon", isPresented: $failed) {} message: { Text("try again in a moment.") }
    }

    private func choose(_ icon: AppIcon) {
        guard icon != selected, !isChanging else { return }
        isChanging = true
        Task {
            do {
                try await UIApplication.shared.setAlternateIconName(icon == .main ? nil : icon.rawValue)
            } catch {
                failed = true
            }
            selected = .current
            isChanging = false
        }
    }
}

private struct IconTile: View {
    let icon: AppIcon
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 8) {
            Image(icon.preview)
                .resizable()
                .frame(width: 80, height: 80)
                .clipShape(.rect(cornerRadius: 18))
                .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(Color.ink.opacity(0.12)) }
                .padding(5)
                .overlay {
                    if isSelected { RoundedRectangle(cornerRadius: 23).strokeBorder(.accent, lineWidth: 3) }
                }
                .accessibilityHidden(true)
            Text(icon.name)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .contentShape(.rect)
    }
}
