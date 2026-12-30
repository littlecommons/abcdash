import SwiftUI

enum AppIcon: String, CaseIterable, Identifiable {
    case main = "AppIcon"
    case cursorDark = "CursorDark"
    case retroDark = "RetroDark"
    case retroLight = "RetroLight"
    case slicedDark = "SlicedDark"
    case slicedLight = "SlicedLight"

    var id: Self { self }

    var name: LocalizedStringKey {
        switch self {
        case .main: "cursor light"
        case .cursorDark: "cursor dark"
        case .retroDark: "retro dark"
        case .retroLight: "retro light"
        case .slicedDark: "sliced dark"
        case .slicedLight: "sliced light"
        }
    }

    var preview: ImageResource {
        switch self {
        case .main: .appIconPreview
        case .cursorDark: .cursorDarkPreview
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

/// The other little commons apps. They link to the website, which has the App Store links, so this
/// app needs no update when one of them launches.
private struct OtherApp: Identifiable {
    let name: String
    let tagline: LocalizedStringResource
    let page: String
    let logo: ImageResource
    /// The picture already has the icon's round corners and edge.
    var isLogoRounded = false

    var id: String { page }
    var url: URL { URL(string: "https://littlecommons.org/\(page)/")! }

    static let all = [
        OtherApp(name: "demora", tagline: "makes changes to your screen-time rules wait", page: "demora", logo: .demoraLogo, isLogoRounded: true),
        OtherApp(name: "roce", tagline: "a racing game where the walls make you faster", page: "roce", logo: .roceLogo),
        OtherApp(name: "ladera", tagline: "a coffee guide to follow while you pour", page: "ladera", logo: .laderaLogo),
        OtherApp(name: "dian", tagline: "a paper-like journal for your days", page: "dian", logo: .dianLogo, isLogoRounded: true),
        OtherApp(name: "dot remote", tagline: "your coffee scale on one calm screen", page: "dot-remote", logo: .dotRemoteLogo),
        OtherApp(name: "so la", tagline: "learn to read sheet music", page: "so-la", logo: .soLaLogo),
        OtherApp(name: "pinza", tagline: "keeps track of your clothes and what needs a wash", page: "pinza", logo: .pinzaLogo),
    ]
}

struct SettingsSheet: View {
    @Binding var appearance: Appearance
    @Environment(\.dismiss) private var dismiss
    @State private var icon = AppIcon.current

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
                    NavigationLink { IconScreen(selected: $icon) } label: {
                        HStack(spacing: 14) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("app icon").font(.headline)
                                Text(icon.name).font(.footnote).foregroundStyle(.quiet)
                            }
                            Spacer(minLength: 0)
                            LogoImage(image: icon.preview)
                            Image(systemName: "chevron.forward")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.quiet)
                                .accessibilityHidden(true)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            BirdLogo(height: 16, relativeTo: .headline)
                            heading("also by little commons")
                        }
                        ForEach(OtherApp.all) { OtherAppLink(app: $0) }
                        Link(destination: URL(string: "https://littlecommons.org")!) {
                            HStack(spacing: 6) {
                                Text("little commons website")
                                Image(systemName: "arrow.up.right").imageScale(.small).accessibilityHidden(true)
                            }
                            .frame(minHeight: 44)
                            .contentShape(.rect)
                        }
                        .foregroundStyle(.accent)
                        .accessibilityHint("Opens the browser")
                    }
                    HStack(spacing: 20) {
                        Link(destination: URL(string: "mailto:hello@littlecommons.org?subject=abcdash")!) {
                            Label("contact", systemImage: "envelope").roundIcon()
                        }
                        .accessibilityHint("Writes an email")
                        .accessibilityShowsLargeContentViewer()
                        Link(destination: URL(string: "https://github.com/littlecommons/abcdash")!) {
                            Label("source code", systemImage: "chevron.left.forwardslash.chevron.right").roundIcon()
                        }
                        .accessibilityHint("Opens GitHub in the browser")
                        .accessibilityShowsLargeContentViewer()
                        Link(destination: URL(string: "https://littlecommons.org/abcdash/privacy")!) {
                            Label("privacy policy", systemImage: "hand.raised").roundIcon()
                        }
                        .accessibilityHint("Opens the browser")
                        .accessibilityShowsLargeContentViewer()
                    }
                    .foregroundStyle(.ink)
                    .frame(maxWidth: .infinity)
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

private struct OtherAppLink: View {
    let app: OtherApp

    var body: some View {
        Link(destination: app.url) {
            HStack(spacing: 14) {
                LogoImage(image: app.logo, isRounded: app.isLogoRounded)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: app.name).foregroundStyle(.accent)
                    Text(app.tagline).font(.footnote).foregroundStyle(.quiet)
                }
                .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .contentShape(.rect)
        }
        .accessibilityLabel("\(app.name), \(app.tagline)")
        .accessibilityHint("Opens the browser")
    }
}

/// An app's icon, small, next to its name.
private struct LogoImage: View {
    let image: ImageResource
    var isRounded = false

    var body: some View {
        Image(image)
            .resizable()
            .interpolation(.high)
            .frame(width: 48, height: 48)
            .clipShape(.rect(cornerRadius: isRounded ? 0 : 11))
            .overlay {
                if !isRounded { RoundedRectangle(cornerRadius: 11).strokeBorder(Color.ink.opacity(0.12)) }
            }
            .accessibilityHidden(true)
    }
}

/// Opens from the settings.
private struct IconScreen: View {
    @Binding var selected: AppIcon
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isChanging = false
    @State private var failed = false

    var body: some View {
        // At the largest text sizes the names need more width, or they break in the middle of a word.
        let width: CGFloat = dynamicTypeSize.isAccessibilitySize ? 150 : 96
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: width), spacing: 12, alignment: .top)], spacing: 20) {
                ForEach(AppIcon.allCases) { icon in
                    Button { choose(icon) } label: { IconTile(icon: icon, isSelected: icon == selected) }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(icon == selected ? .isSelected : [])
                }
            }
            .padding(20)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .foregroundStyle(.ink)
        .background(.canvas)
        .navigationTitle("app icon")
        .navigationBarTitleDisplayMode(.inline)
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
