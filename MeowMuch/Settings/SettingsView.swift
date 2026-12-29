import SwiftUI

/// The Settings window.
struct SettingsView: View {
    @ObservedObject var appModel: AppModel
    let hotkeys: HotkeyCenter

    @AppStorage(SettingsKey.hoverDelay) private var hoverDelay = 0.15
    @AppStorage(SettingsKey.showOnAllDisplays) private var showOnAllDisplays = false

    var body: some View {
        // Two tabs, so the window fits on a laptop screen.
        TabView {
            general.tabItem { Text("General") }
            shortcuts.tabItem { Text("Shortcuts") }
        }
        .padding(.top, 10)
        .frame(width: 440)
        .fixedSize()
    }

    private var general: some View {
        Form {
            Section("General") {
                LaunchAtLoginRow()
                Toggle("Show on all displays", isOn: $showOnAllDisplays)
            }
            Section("Notch") {
                LabeledContent("Hover delay") {
                    HStack {
                        Slider(value: $hoverDelay, in: 0...0.6, step: 0.05)
                            .labelsHidden()
                        Text("\(Int((hoverDelay * 1000).rounded())) ms")
                            .monospacedDigit()
                            .frame(width: 56, alignment: .trailing)
                    }
                }
                Picker("When both are active, show", selection: $appModel.priority) {
                    ForEach(LiveActivity.prioritizable) { Text($0.title).tag($0) }
                }
                IconColorRow(iconColor: $appModel.iconColor)
                Toggle("Show the cat", isOn: $appModel.showsPet)
                ClipboardRow(clipboard: appModel.clipboard)
            }
            Section("Claude Code") {
                ClaudeProgressRow()
            }
        }
        .formStyle(.grouped)
    }

    private var shortcuts: some View {
        Form {
            Section("Stopwatch shortcuts") {
                recorders(HotkeyAction.stopwatchActions)
            }
            Section {
                recorders(HotkeyAction.musicActions)
            } header: {
                Text("Music shortcuts")
            } footer: {
                Text("Shortcuts work in any app. Click one to change it.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private func recorders(_ actions: [HotkeyAction]) -> some View {
        ForEach(actions) { ShortcutRecorder(action: $0, hotkeys: hotkeys) }
    }
}

private struct IconColorRow: View {
    @Binding var iconColor: IconColor

    var body: some View {
        LabeledContent("Icon color") {
            HStack {
                if iconColor != .white {
                    Button("Reset") { iconColor = .white }
                }
                ColorPicker(
                    "Icon color",
                    selection: Binding(get: { iconColor.picked }, set: { iconColor = IconColor($0) }),
                    supportsOpacity: false)
                    .labelsHidden()
            }
        }
    }
}

private struct ClipboardRow: View {
    @ObservedObject var clipboard: ClipboardHistory

    var body: some View {
        Toggle("Remember what I copy", isOn: $clipboard.isOn)
    }
}

private struct ClaudeProgressRow: View {
    @State private var isOn = ClaudeHooks().isInstalled
    @State private var errorMessage: String?

    var body: some View {
        Toggle(isOn: Binding(get: { isOn }, set: set)) {
            Text("Show task progress")
            if let errorMessage {
                Text(errorMessage).foregroundStyle(.orange)
            } else {
                Text("Adds hooks to ~/.claude/settings.json. Turning this off removes them.")
            }
        }
    }

    private func set(_ enabled: Bool) {
        errorMessage = nil
        do {
            if enabled { try ClaudeHooks().install() } else { try ClaudeHooks().uninstall() }
        } catch {
            errorMessage = error.localizedDescription
        }
        isOn = ClaudeHooks().isInstalled
    }
}

private struct LaunchAtLoginRow: View {
    @StateObject private var launchAtLogin = LaunchAtLogin()

    var body: some View {
        Toggle(isOn: Binding(get: { launchAtLogin.isEnabled }, set: launchAtLogin.set)) {
            Text("Launch at login")
            if let note {
                Text(note).foregroundStyle(.orange)
            }
        }
        // Catch changes made in System Settings while this window was in the background.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            launchAtLogin.refresh()
        }
        if launchAtLogin.needsApproval {
            Button("Open Login Items Settings…", action: launchAtLogin.openSystemSettings)
        }
    }

    private var note: String? {
        if let error = launchAtLogin.errorMessage { return error }
        if launchAtLogin.needsApproval { return "Allow MeowMuch in System Settings to finish." }
        if !launchAtLogin.isInstalled { return "Install MeowMuch in Applications before turning this on." }
        return nil
    }
}
