import SwiftUI
import AppKit

struct SidebarView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Leaves room for the window's traffic-light buttons.
            Color.clear.frame(height: 38)

            HStack(spacing: 10) {
                KairoLogo(size: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Kairo")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(KColor.textPrimary)
                    Text("One commit at a time")
                        .font(.system(size: 10.5))
                        .foregroundStyle(KColor.textSecondary)
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 26)

            VStack(spacing: 2) {
                ForEach(AppSection.allCases) { section in
                    SidebarItem(section: section, isSelected: appState.selection == section) {
                        appState.navigate(to: section)
                    }
                }
            }
            .padding(.horizontal, 10)

            Spacer(minLength: 16)

            ProfileButton()
                .padding(.horizontal, 10)
                .padding(.bottom, 14)
        }
        .frame(maxHeight: .infinity)
        .background(KColor.sidebar)
    }
}

private struct SidebarItem: View {
    let section: AppSection
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.accentChoice) private var accent
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: section.symbol)
                    .font(.system(size: 13.5, weight: .medium))
                    .frame(width: 20)
                    .foregroundStyle(isSelected ? accent.color : KColor.textSecondary)
                Text(section.title)
                    .font(.system(size: 13.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? accent.color : KColor.textPrimary)
                Spacer()
                if let key = section.shortcut, hovering && !isSelected {
                    Text("⌘\(String(key.character))")
                        .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                        .foregroundStyle(KColor.textTertiary)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(
                RoundedRectangle(cornerRadius: KRadius.control, style: .continuous)
                    .fill(isSelected ? accent.softFill : (hovering ? KColor.subtleFill : .clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hovering = h } }
        .accessibilityLabel(section.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct ProfileButton: View {
    @Environment(AppState.self) private var appState
    @Environment(DataStore.self) private var dataStore
    @AppStorage(SettingsKey.userName) private var userName = ""
    @Environment(\.accentChoice) private var accent
    @State private var hovering = false

    var body: some View {
        Menu {
            Button("Profile…") { appState.showProfile = true }
            Button("Preferences…") { appState.navigate(to: .settings) }
            if dataStore.isDemo {
                Button("Exit Demo Account") { DemoSwitch.exit(appState: appState, dataStore: dataStore) }
            } else {
                Button("Try the Demo Account") { DemoSwitch.enter(appState: appState, dataStore: dataStore) }
            }
            Divider()
            Button("About Kairo") {
                NSApp.orderFrontStandardAboutPanel(nil)
            }
            Divider()
            Button("Quit Kairo") { NSApp.terminate(nil) }
        } label: {
            HStack(spacing: 10) {
                AvatarView(name: userName, size: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text(userName.isEmpty ? "Set your name" : userName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(KColor.textPrimary)
                        .lineLimit(1)
                    Text(dataStore.isDemo ? "Demo account" : "Local profile")
                        .font(.system(size: 10.5))
                        .foregroundStyle(KColor.textSecondary)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(KColor.textTertiary)
            }
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(hovering ? KColor.subtleFill : .clear)
            )
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .onHover { hovering = $0 }
        .help("Profile and app menu")
    }
}

struct AvatarView: View {
    let name: String
    var size: CGFloat = 30
    @Environment(\.accentChoice) private var accent

    private var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap(\.first).map(String.init).joined()
        return letters.isEmpty ? "K" : letters.uppercased()
    }

    var body: some View {
        Circle()
            .fill(LinearGradient(colors: [accent.color.opacity(0.9), KColor.secondaryAccent], startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: size, height: size)
            .overlay(Text(initials).font(.system(size: size * 0.38, weight: .semibold)).foregroundStyle(.white))
            .accessibilityHidden(true)
    }
}

/// Edits the local profile (name only; nothing leaves the Mac).
struct ProfileSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsKey.userName) private var userName = ""
    @State private var draft = ""

    var body: some View {
        VStack(alignment: .leading, spacing: KSpacing.card) {
            HStack(spacing: 14) {
                AvatarView(name: draft, size: 48)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Profile").font(KFont.sectionTitle)
                    Text("Your name is used for greetings. It stays on this Mac.")
                        .font(KFont.secondary).foregroundStyle(KColor.textSecondary)
                }
            }
            FormField(label: "Name") {
                TextField("Your name", text: $draft)
                    .textFieldStyle(KTextFieldStyle())
                    .onSubmit(save)
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.buttonStyle(SecondaryButtonStyle()).keyboardShortcut(.cancelAction)
                Button("Save", action: save).buttonStyle(PrimaryButtonStyle()).keyboardShortcut(.defaultAction)
            }
        }
        .padding(KSpacing.section)
        .frame(width: 420)
        .background(KColor.card)
        .onAppear { draft = userName }
    }

    private func save() {
        userName = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        dismiss()
    }
}
