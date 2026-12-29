import Foundation

/// Reads and controls macOS "Now Playing", which includes YouTube Music in Chrome.
///
/// Since macOS 15.4, Apple only lets its own programs use the private MediaRemote
/// framework. `/usr/bin/perl` is one of those, so mediaremote-adapter
/// (github.com/ungive/mediaremote-adapter) runs a small script in perl, which loads
/// a helper framework that talks to MediaRemote for us. Both are bundled in the app;
/// see Vendor/MediaRemoteAdapter.
///
/// One long-running "stream" process prints a line of JSON for each change. Each
/// button press runs a separate, short-lived process.
@MainActor
final class MediaRemoteProvider: NowPlayingProvider {
    var onUpdate: ((NowPlayingInfo?) -> Void)?

    private let framework: URL?
    private var stream: Process?
    private var restartTask: Task<Void, Never>?
    private var restartDelay = 1.0

    init(framework: URL? = Bundle.main.privateFrameworksURL?
        .appendingPathComponent("MediaRemoteAdapter.framework")) {
        self.framework = framework
    }

    // MARK: - Reading

    func start() {
        guard stream == nil,
              let process = makeProcess(["stream", "--micros", "--debounce=100"]) else { return }

        let output = Pipe()
        process.standardOutput = output

        // Runs on a background thread, one call at a time.
        let reader = StreamReader()
        output.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty {  // the process ended
                handle.readabilityHandler = nil
                return
            }
            for info in reader.read(data) {
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { self?.received(info, from: process) }
                }
            }
        }
        process.terminationHandler = { [weak self] process in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.streamEnded(process) }
            }
        }

        do {
            try process.run()
            stream = process
        } catch {
            NSLog("MeowMuch: couldn't start the now-playing helper: \(error)")
        }
    }

    func stop() {
        restartTask?.cancel()
        let process = stream
        stream = nil  // first, so streamEnded knows this was on purpose
        process?.terminate()
    }

    private func received(_ info: NowPlayingInfo?, from process: Process) {
        guard process === stream else { return }
        restartDelay = 1
        onUpdate?(info)
    }

    /// The helper stopped by itself. Try again, waiting longer each time.
    private func streamEnded(_ process: Process) {
        guard process === stream else { return }
        stream = nil
        onUpdate?(nil)

        let delay = restartDelay
        restartDelay = min(delay * 2, 60)
        restartTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            self?.start()
        }
    }

    // MARK: - Controls

    func togglePlayPause() { send(.togglePlayPause) }
    func nextTrack() { send(.nextTrack) }
    func previousTrack() { send(.previousTrack) }

    func seek(to position: TimeInterval) {
        run(["seek", String(Int(max(0, position) * 1_000_000))])
    }

    private func send(_ command: MediaRemotePayload.Command) {
        run(["send", String(command.rawValue)])
    }

    private func run(_ arguments: [String]) {
        do {
            try makeProcess(arguments)?.run()
        } catch {
            NSLog("MeowMuch: couldn't control playback: \(error)")
        }
    }

    // MARK: - Helper process

    private func makeProcess(_ arguments: [String]) -> Process? {
        guard let framework,
              let script = Bundle(url: framework)?
                  .url(forResource: "mediaremote-adapter", withExtension: "pl") else {
            NSLog("MeowMuch: the now-playing helper is missing from the app")
            return nil
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        process.arguments = [script.path, framework.path] + arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        return process
    }
}

/// Turns chunks of the stream's output into now-playing updates.
/// Only ever used by one readability handler, which never overlaps itself.
private final class StreamReader: @unchecked Sendable {
    private var buffer = Data()
    private var payload = MediaRemotePayload()

    /// Returns one update for each complete line received.
    func read(_ data: Data) -> [NowPlayingInfo?] {
        buffer.append(data)
        // Artwork makes some lines huge, so they arrive in many chunks.
        guard data.contains(UInt8(ascii: "\n")) else { return [] }
        var lines = buffer.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)
        buffer = Data(lines.removeLast())

        var updates: [NowPlayingInfo?] = []
        for line in lines where payload.apply(line: Data(line)) {
            updates.append(payload.info())
        }
        return updates
    }
}
