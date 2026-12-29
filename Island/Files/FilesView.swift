import SwiftUI
import UniformTypeIdentifiers

/// The Files tab: drop files on AirDrop to send them, or on the tray to keep them handy.
struct FilesView: View {
    @ObservedObject var tray: FileTray
    /// Closes the island, so it isn't in front of the AirDrop window.
    let onSend: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            AirDropTile(hasFiles: !available.isEmpty) { send($0 ?? available) }
            trayArea
        }
        .padding(.horizontal, 28)
        .padding(.top, 8)
        .padding(.bottom, 16)
        .onAppear(perform: tray.refresh)
    }

    private var available: [URL] { tray.files.filter { !$0.isMissing }.map(\.url) }

    private func send(_ urls: [URL]) {
        onSend()
        AirDrop.send(urls)
    }

    // Drops here are handled by the whole island, in IslandRootView.
    private var trayArea: some View {
        Group {
            if tray.files.isEmpty {
                VStack(spacing: 5) {
                    Image(systemName: "tray.and.arrow.down").font(.system(size: 22, weight: .medium))
                    Text("Drop files here to keep them handy")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                }
                .foregroundStyle(.white.opacity(0.5))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(spacing: 4) {
                    HStack {
                        Text(tray.files.count == 1 ? "1 file" : "\(tray.files.count) files")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.45))
                        Spacer()
                        PillButton(title: "Clear") {
                            withAnimation(IslandMetrics.spring) { tray.clear() }
                        }
                        .help("Empties the tray. Your files stay where they are.")
                    }
                    ScrollView(.horizontal) {
                        LazyHStack(spacing: 6) {
                            ForEach(tray.files) { TrayFileView(file: $0, tray: tray) }
                        }
                    }
                    .scrollIndicators(.never)
                }
                .padding(10)
            }
        }
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(.white.opacity(0.2), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
        }
    }
}

private struct AirDropTile: View {
    let hasFiles: Bool
    /// Gets the dropped files, or nil to send everything in the tray.
    let onSend: ([URL]?) -> Void
    @State private var isTargeted = false

    var body: some View {
        Button { onSend(nil) } label: {
            VStack(spacing: 6) {
                Image(systemName: "dot.radiowaves.up.forward").font(.system(size: 26, weight: .medium))
                Text("AirDrop").font(.system(size: 13, weight: .semibold, design: .rounded))
                Text(hasFiles ? "Send the tray" : "Drop to send")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .opacity(0.7)
            }
            .foregroundStyle(.blue)
            .frame(width: 116)
            .frame(maxHeight: .infinity)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(.blue.opacity(isTargeted ? 0.4 : 0.18))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!hasFiles)
        .onDrop(of: [.fileURL], isTargeted: $isTargeted) { providers in
            FileDrop.load(providers) { onSend($0) }
        }
        .animation(.easeOut(duration: 0.15), value: isTargeted)
    }
}

/// Click to open, drag to use somewhere else.
private struct TrayFileView: View {
    let file: TrayFile
    let tray: FileTray
    @State private var isHovering = false

    var body: some View {
        VStack(spacing: 3) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: file.url.path))
                .resizable()
                .frame(width: 44, height: 44)
            Text(file.url.lastPathComponent)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.8))
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .frame(width: 68)
        .padding(.vertical, 3)
        .background(RoundedRectangle(cornerRadius: 9).fill(.white.opacity(isHovering ? 0.12 : 0)))
        .contentShape(Rectangle())
        .opacity(file.isMissing ? 0.35 : 1)
        .onTapGesture { if !file.isMissing { NSWorkspace.shared.open(file.url) } }
        .onDrag { NSItemProvider(object: file.url as NSURL) }
        .overlay(alignment: .topTrailing) {
            if isHovering {
                RemoveButton(label: "Remove from tray") {
                    withAnimation(IslandMetrics.spring) { tray.remove(file) }
                }
            }
        }
        .onHover { isHovering = $0 }
        .help(file.isMissing ? "This file was moved or deleted" : file.url.lastPathComponent)
        .accessibilityLabel(file.url.lastPathComponent)
        .accessibilityAddTraits(.isButton)
    }
}

enum FileDrop {
    /// Reads the files from a drop, then hands them over together.
    @MainActor
    static func load(_ providers: [NSItemProvider], then action: @escaping @MainActor ([URL]) -> Void) -> Bool {
        let providers = providers.filter { $0.canLoadObject(ofClass: URL.self) }
        guard !providers.isEmpty else { return false }
        Task {
            var urls: [URL] = []
            for provider in providers {
                let url: URL? = await withCheckedContinuation { continuation in
                    _ = provider.loadObject(ofClass: URL.self) { url, _ in continuation.resume(returning: url) }
                }
                if let url, url.isFileURL { urls.append(url) }
            }
            if !urls.isEmpty { action(urls) }
        }
        return true
    }
}
