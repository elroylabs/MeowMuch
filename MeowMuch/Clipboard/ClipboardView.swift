import SwiftUI

/// The Clipboard tab: recent copies. Click one to copy it again.
struct ClipboardView: View {
    @ObservedObject var clipboard: ClipboardHistory

    var body: some View {
        if !clipboard.isOn {
            TabMessage(
                symbol: "doc.on.clipboard", title: "Clipboard history is off",
                detail: "MeowMuch can remember your last \(ClipboardHistory.limit) copies until it quits. Passwords copied from most password managers are skipped.",
                buttonTitle: "Turn on") { clipboard.isOn = true }
        } else if clipboard.access == .needsPermission {
            TabMessage(
                symbol: "lock.fill", title: "macOS is blocking the clipboard",
                detail: "In Privacy & Security, open the paste settings and set MeowMuch to Allow.",
                buttonTitle: "Open System Settings") { SystemSettings.open("Privacy_Pasteboard") }
        } else if clipboard.items.isEmpty {
            TabMessage(
                symbol: "doc.on.clipboard", title: "Nothing copied yet",
                detail: "Text and pictures you copy will show up here.")
        } else {
            ScrollView {
                LazyVStack(spacing: 4) {
                    HStack {
                        Text("Click to copy again")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.45))
                        Spacer()
                        PillButton(title: "Clear", action: clipboard.clear)
                    }
                    ForEach(clipboard.items) { ClipboardRow(item: $0, clipboard: clipboard) }
                }
                .padding(.vertical, 10)
            }
            .scrollIndicators(.never)
            .padding(.horizontal, 28)
            .padding(.bottom, 8)
        }
    }
}

private struct ClipboardRow: View {
    let item: ClipboardItem
    let clipboard: ClipboardHistory
    @State private var isHovering = false
    @State private var copies = 0
    @State private var showsCheck = false

    var body: some View {
        HStack(spacing: 6) {
            Button {
                withAnimation(IslandMetrics.spring) { clipboard.copy(item) }
                copies += 1
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: showsCheck ? "checkmark" : symbol)
                        .foregroundStyle(showsCheck ? .green : .white.opacity(0.5))
                        .frame(width: 16)
                    content
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if isHovering {
                RemoveButton(label: "Remove") {
                    withAnimation(IslandMetrics.spring) { clipboard.remove(item) }
                }
            }
        }
        .font(.system(size: 12, weight: .medium, design: .rounded))
        .foregroundStyle(.white)
        .padding(.horizontal, 8)
        .frame(height: 26)
        .background(RoundedRectangle(cornerRadius: 7).fill(.white.opacity(isHovering ? 0.12 : 0.05)))
        .onHover { isHovering = $0 }
        .task(id: copies) {
            guard copies > 0 else { return }
            showsCheck = true
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { showsCheck = false }
        }
    }

    private var symbol: String {
        switch item.content {
        case .text(let text): text.hasPrefix("http") ? "link" : "text.alignleft"
        case .image: "photo"
        }
    }

    @ViewBuilder
    private var content: some View {
        switch item.content {
        case .text(let text):
            // The start is enough for one line, however much was copied.
            Text(text.prefix(200).split(whereSeparator: \.isWhitespace).joined(separator: " "))
                .lineLimit(1)
        case .image:
            if let thumbnail = item.thumbnail {
                Image(nsImage: thumbnail).resizable().scaledToFit().frame(height: 20)
            }
            Text("Picture").foregroundStyle(.white.opacity(0.6))
        }
    }
}
