import SwiftUI

/// The Settings window.
struct SettingsView: View {
    @ObservedObject var appModel: AppModel
    let hotkeys: HotkeyCenter

    @AppStorage(SettingsKey.hoverDelay) private var hoverDelay = 0.15
    @AppStorage(SettingsKey.showOnAllDisplays) private var showOnAllDisplays = false

    var body: some View {
        // Tabs, so the window fits on a laptop screen.
        TabView {
            general.tabItem { Text("General") }
            if appModel.battery.hasBattery {
                BatteryTab(battery: appModel.battery).tabItem { Text("Battery") }
            }
            shortcuts.tabItem { Text("Shortcuts") }
            AboutTab(updates: appModel.updates).tabItem { Text("About") }
        }
        .padding(.top, 10)
        .frame(width: 440)
        .fixedSize()
    }

    private var general: some View {
        Form {
            NewVersionSection(updates: appModel.updates)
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
                IconColorRow(iconColor: $appModel.iconColor)
                Toggle("Show the cat", isOn: $appModel.showsPet)
                if appModel.showsPet { CatBreedRow(breed: $appModel.catBreed) }
                ClipboardRow(clipboard: appModel.clipboard)
            }
            Section("AI assistant") {
                AssistantRows(assistant: appModel.assistant)
            }
            // The menu bar icon can end up hidden behind the notch, so offer it here too.
            Section {
                Button("Quit MeowMuch") { NSApp.terminate(nil) }
                    .frame(maxWidth: .infinity)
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

private struct NewVersionSection: View {
    @ObservedObject var updates: UpdateChecker

    var body: some View {
        if let version = updates.newVersion {
            Section {
                LabeledContent("MeowMuch \(version) is available") {
                    Button("Download…", action: updates.openDownloadPage)
                }
            }
        }
    }
}

private struct AboutTab: View {
    @ObservedObject var updates: UpdateChecker

    var body: some View {
        Form {
            NewVersionSection(updates: updates)
            Section {
                LabeledContent("Version", value: updates.currentVersion)
                Link("MeowMuch on GitHub", destination: UpdateChecker.website)
            }
            Section {
                Toggle(isOn: $updates.checksAutomatically) {
                    Text("Check for updates automatically")
                    Text("Asks GitHub once a day whether there's a new version.")
                }
                LabeledContent {
                    Button("Check Now") { Task { await updates.check() } }
                        .disabled(updates.status == .checking)
                } label: {
                    Text(message)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var message: String {
        switch updates.status {
        case .idle: "Check for updates"
        case .checking: "Checking…"
        case .upToDate: updates.newVersion == nil ? "You have the newest version" : "There's a new version"
        case .failed: "Couldn't check. Try again later."
        }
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

/// A picture of each cat to click on.
private struct CatBreedRow: View {
    @Binding var breed: CatBreed

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            LabeledContent("Cat", value: breed.title)
            HStack(spacing: 8) {
                ForEach(CatBreed.allCases) { option in
                    Button { breed = option } label: { tile(option) }
                        .buttonStyle(.plain)
                        .help(option.title)
                        .accessibilityLabel(option.title)
                        .accessibilityAddTraits(option == breed ? .isSelected : [])
                }
            }
        }
    }

    /// On black, as in the notch.
    private func tile(_ option: CatBreed) -> some View {
        Canvas { graphics, size in
            let scale = 0.85
            graphics.translateBy(
                x: (size.width - PetDrawing.canvas.width * scale) / 2,
                y: size.height - PetDrawing.canvas.height * scale - 4)
            graphics.scaleBy(x: scale, y: scale)
            PetDrawing(pose: PetPose(), breed: option).draw(in: graphics)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 44)
        .background(.black, in: RoundedRectangle(cornerRadius: 10))
        .overlay {
            if option == breed {
                RoundedRectangle(cornerRadius: 10).strokeBorder(Color.accentColor, lineWidth: 2.5)
            }
        }
        .contentShape(Rectangle())
    }
}

private struct ClipboardRow: View {
    @ObservedObject var clipboard: ClipboardHistory

    var body: some View {
        Toggle("Remember what I copy", isOn: $clipboard.isOn)
    }
}

private struct AssistantRows: View {
    @ObservedObject var assistant: AssistantActivityModel
    @State private var isOn = false
    @State private var errorMessage: String?

    var body: some View {
        Picker("Assistant", selection: Binding(get: { assistant.provider }, set: choose)) {
            ForEach(AssistantProvider.allCases) { Text($0.title).tag($0) }
        }
        Toggle(isOn: Binding(get: { isOn }, set: turn)) {
            Text("Show task progress")
            if let errorMessage {
                Text(errorMessage).foregroundStyle(.orange)
            } else {
                Text(note)
            }
        }
        .onAppear(perform: refresh)
    }

    private var note: String {
        if assistant.provider == .chatGPT, isOn {
            return "One more step: type /hooks in Codex and approve MeowMuch."
        }
        return "Works with \(assistant.provider.tools). Adds hooks to its settings, and removes them when off."
    }

    private func choose(_ provider: AssistantProvider) {
        attempt { try assistant.switchTo(provider) }
    }

    private func turn(_ enabled: Bool) {
        let hooks = AssistantHooks(assistant.provider)
        attempt {
            if enabled { try hooks.install() } else { try hooks.uninstall() }
        }
    }

    private func attempt(_ change: () throws -> Void) {
        errorMessage = nil
        do { try change() } catch { errorMessage = error.localizedDescription }
        refresh()
    }

    private func refresh() {
        isOn = AssistantHooks(assistant.provider).isInstalled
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
