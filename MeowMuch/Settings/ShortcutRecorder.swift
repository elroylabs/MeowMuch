import AppKit
import Carbon.HIToolbox
import SwiftUI

/// A settings row for one shortcut. Click it, then press the new combination.
struct ShortcutRecorder: View {
    let action: HotkeyAction
    @ObservedObject var hotkeys: HotkeyCenter

    @State private var monitor: Any?
    @State private var message: String?

    private var isRecording: Bool { monitor != nil }

    var body: some View {
        LabeledContent {
            HStack(spacing: 6) {
                Button(buttonTitle) {
                    if isRecording { stopRecording() } else { startRecording() }
                }
                Button {
                    stopRecording()
                    hotkeys.set(nil, for: action)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.borderless)
                .help("Turn off this shortcut")
                .disabled(hotkeys.shortcuts[action] == nil)
            }
        } label: {
            Text(action.title)
            if let note = message ?? failureNote {
                Text(note).foregroundStyle(.orange)
            }
        }
        .onDisappear(perform: stopRecording)
        // Clicking another window cancels recording.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
            stopRecording()
        }
    }

    private var buttonTitle: String {
        if isRecording { return "Press keys…" }
        return hotkeys.shortcuts[action]?.displayString ?? "Off"
    }

    private var failureNote: String? {
        hotkeys.failedActions.contains(action) ? "Unavailable. Another app may be using it." : nil
    }

    private func startRecording() {
        message = nil
        hotkeys.suspend()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            MainActor.assumeIsolated { handle(event) }
            return nil  // swallow the key press
        }
    }

    private func handle(_ event: NSEvent) {
        if Int(event.keyCode) == kVK_Escape {
            stopRecording()
        } else if let shortcut = Shortcut(event: event) {
            stopRecording()
            if let conflict = hotkeys.set(shortcut, for: action) {
                message = "\(shortcut.displayString) is already used for “\(conflict.title)”."
            }
        } else {
            message = "Include ⌃, ⌥ or ⌘. Press Esc to cancel."
        }
    }

    private func stopRecording() {
        guard let monitor else { return }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
        hotkeys.resume()
    }
}
