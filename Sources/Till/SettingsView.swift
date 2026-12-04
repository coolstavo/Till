import ServiceManagement
import SwiftUI
import UserNotifications

struct SettingsView: View {
    @ObservedObject var store: CountdownStore
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError = ""
    @State private var notificationsDenied = false

    var body: some View {
        Form {
            Section { hero }

            Section {
                HStack(spacing: 10) {
                    ForEach(MenuBarStyle.allCases) { styleTile($0) }
                }
                .padding(.vertical, 2)
                Picker("Show", selection: $store.pinnedID) {
                    Text("Next countdown").tag(UUID?.none)
                    if !store.countdowns.isEmpty { Divider() }
                    ForEach(store.countdowns) { c in
                        Text("\(c.emoji)  \(c.title)").tag(UUID?.some(c.id))
                    }
                }
            } header: {
                Text("Menu bar")
            } footer: {
                Text("Pin a countdown to always show it, or let Till show whichever comes next.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                Toggle("Notify me when a countdown ends", isOn: $store.notify)
                if notificationsDenied && store.notify {
                    Button("Allow notifications in System Settings…") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!)
                    }
                    .font(.callout)
                }
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { setLaunchAtLogin(launchAtLogin) }
                if !loginError.isEmpty {
                    Text(loginError).font(.caption).foregroundStyle(.red)
                }
            } header: {
                Text("Behaviour")
            }

            Section("Shortcuts") {
                shortcutRow("Open Till", keys: ["⌥", "⌘", "K"])
                shortcutRow("New countdown", keys: ["⌘", "N"])
                shortcutRow("Save countdown", keys: ["⌘", "↩"])
                shortcutRow("Cancel editing", keys: ["esc"])
            }

            Section("About") {
                LabeledContent("Made by", value: "Gustavo Henrique Costa Araújo")
                aboutLink("gustavoworks.com", url: "https://gustavoworks.com", symbol: "safari")
                aboutLink("GitHub", url: "https://github.com/coolstavo/Till", symbol: "chevron.left.forwardslash.chevron.right")
            }
        }
        .formStyle(.grouped)
        .frame(width: 500, height: 640)
        .task { await checkNotifications() }
    }

    private var hero: some View {
        HStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 60, height: 60)
            VStack(alignment: .leading, spacing: 2) {
                Text("Till").font(.system(size: 20, weight: .bold, design: .rounded))
                Text("Count down to anything from your menu bar.").foregroundStyle(.secondary)
                Text("by Gustavo Henrique Costa Araújo").font(.caption).foregroundStyle(.secondary)
                Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")")
                    .font(.caption).foregroundStyle(.tertiary)
            }
            Spacer()
        }
        .padding(.vertical, 4)
    }

    private func styleTile(_ style: MenuBarStyle) -> some View {
        let selected = store.menuBarStyle == style
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let sample = store.menuBarCountdown(.now)
        let preview: String = switch style {
        case .iconAndTime: "⌛︎ " + (sample.map { TimeText.short($0.remaining(.now)) } ?? "12d")
        case .emojiAndTime: (sample?.emoji ?? "🎂") + " " + (sample.map { TimeText.short($0.remaining(.now)) } ?? "12d")
        case .iconOnly: "⌛︎"
        }
        return Button {
            withAnimation(.smooth) { store.menuBarStyle = style }
        } label: {
            VStack(spacing: 6) {
                Text(preview)
                    .font(.system(size: 13, weight: .medium).monospacedDigit())
                    .padding(.horizontal, 8)
                    .frame(height: 22)
                    .background(Capsule().fill(.primary.opacity(0.07)))
                Text(style.label).font(.system(size: 11, weight: .semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(shape.fill(selected ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.035)))
            .overlay(shape.strokeBorder(selected ? Color.accentColor.opacity(0.9) : Color.primary.opacity(0.08),
                                        lineWidth: selected ? 1.5 : 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
    }

    private func aboutLink(_ title: String, url: String, symbol: String) -> some View {
        Link(destination: URL(string: url)!) { Label(title, systemImage: symbol) }.font(.callout)
    }

    private func shortcutRow(_ title: String, keys: [String]) -> some View {
        LabeledContent(title) {
            HStack(spacing: 3) {
                ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
                    Text(key)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .frame(minWidth: 20, minHeight: 20)
                        .padding(.horizontal, 3)
                        .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(.quaternary))
                        .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(.primary.opacity(0.1)))
                }
            }
        }
    }

    private func checkNotifications() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationsDenied = settings.authorizationStatus == .denied
    }

    private func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = ""
        } catch {
            loginError = error.localizedDescription
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}
