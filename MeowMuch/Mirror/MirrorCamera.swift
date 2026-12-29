@preconcurrency import AVFoundation

/// Runs the camera for the Mirror tab. Nothing is recorded or saved.
@MainActor
final class MirrorCamera: ObservableObject {
    enum State { case off, on, denied, noCamera }

    @Published private(set) var state = State.off
    let session = AVCaptureSession()

    /// Starting a camera is slow, so it happens off the main thread, one step at a time.
    private let queue = DispatchQueue(label: "MeowMuch.Mirror")
    private var isWanted = false

    /// Only ever called by clicking the button.
    func start() {
        isWanted = true
        Task {
            let isAllowed = await AVCaptureDevice.requestAccess(for: .video)
            // You may have left the tab while macOS was asking.
            guard isWanted else { return }
            guard isAllowed else { return state = .denied }
            guard addCamera() else { return state = .noCamera }
            state = .on
            queue.async { [session] in session.startRunning() }
        }
    }

    func stop() {
        isWanted = false
        state = .off
        queue.async { [session] in
            if session.isRunning { session.stopRunning() }
        }
    }

    private func addCamera() -> Bool {
        // Look again each time, in case a camera was plugged in or removed.
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.inputs.forEach(session.removeInput)
        guard let camera = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: camera),
              session.canAddInput(input)
        else { return false }
        session.addInput(input)
        return true
    }
}
