import SwiftUI

/// The Settings window.
struct SettingsView: View {
    @ObservedObject var appModel: AppModel
    let hotkeys: HotkeyCenter

    @AppStorage(SettingsKey.hoverDelay) private var hoverDelay = 0.15
    @AppStorage(SettingsKey.showOnAllDisplays) private var showOnAllDisplays = false

    var body: some View {
        Form {
            Section("General") {
                LaunchAtLoginRow()
                Toggle("Show on all displays", isOn: $showOnAllDisplays)
            }
            Section("Island") {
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
                Toggle("Show the cat", isOn: $appModel.showsPet)
            }
            Section("Claude Code") {
                ClaudeProgressRow()
            }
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
        .frame(width: 440)
        .fixedSize()
    }

    private func recorders(_ actions: [HotkeyAction]) -> some View {
        ForEach(actions) { ShortcutRecorder(action: $0, hotkeys: hotkeys) }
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
        if launchAtLogin.needsApproval { return "Allow Island in System Settings to finish." }
        if !launchAtLogin.isInstalled { return "Install Island in Applications before turning this on." }
        return nil
    }
}
