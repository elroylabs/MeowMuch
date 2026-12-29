import Combine
import Foundation

/// Now-playing state for the UI. It takes updates from any `NowPlayingProvider` and
/// smooths out the short gaps players leave between songs.
@MainActor
final class NowPlayingModel: ObservableObject {
    @Published private(set) var info: NowPlayingInfo?
    @Published private(set) var artwork: Artwork?
    /// Whether to show music beside the notch. Stays on for a moment after playback
    /// stops, so the island doesn't close and reopen between songs.
    @Published private(set) var isActive = false

    private let provider: NowPlayingProvider
    private var clearInfoTask: Task<Void, Never>?
    private var clearArtworkTask: Task<Void, Never>?
    private var deactivateTask: Task<Void, Never>?

    init(provider: NowPlayingProvider) {
        self.provider = provider
        provider.onUpdate = { [weak self] in self?.update($0) }
    }

    func start() { provider.start() }
    func stop() { provider.stop() }

    // MARK: - Controls

    // These do nothing without a player: otherwise macOS may open the Music app.

    func togglePlayPause() {
        guard info != nil else { return }
        provider.togglePlayPause()
    }

    func nextTrack() {
        guard info?.canSkipNext == true else { return }
        provider.nextTrack()
    }

    func previousTrack() {
        guard info?.canSkipPrevious == true else { return }
        provider.previousTrack()
    }

    func seek(to position: TimeInterval) {
        // Move the bar right away instead of waiting for the player to confirm.
        info?.position = position
        info?.positionDate = Date()
        provider.seek(to: position)
    }

    // MARK: - Updates

    private func update(_ new: NowPlayingInfo?) {
        updateActive(isPlaying: new?.isPlaying ?? false)

        clearInfoTask?.cancel()
        clearInfoTask = nil
        guard let new else {
            clearInfoTask = after(1) { model in
                model.info = nil
                model.artwork = nil
            }
            return
        }

        let old = info
        info = new

        if let data = new.artworkData {
            clearArtworkTask?.cancel()
            clearArtworkTask = nil
            if data != old?.artworkData || artwork == nil { artwork = Artwork(data: data) }
        } else if artwork != nil, clearArtworkTask == nil {
            // New art usually follows within a moment. Keep the old cover until then.
            clearArtworkTask = after(1.5) { model in
                model.artwork = nil
                model.clearArtworkTask = nil
            }
        }
    }

    private func updateActive(isPlaying: Bool) {
        if isPlaying {
            deactivateTask?.cancel()
            deactivateTask = nil
            if !isActive { isActive = true }
        } else if isActive, deactivateTask == nil {
            deactivateTask = after(2) { model in
                model.isActive = false
                model.deactivateTask = nil
            }
        }
    }

    private func after(
        _ seconds: Double, _ action: @escaping @MainActor (NowPlayingModel) -> Void
    ) -> Task<Void, Never> {
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self else { return }
            action(self)
        }
    }
}
