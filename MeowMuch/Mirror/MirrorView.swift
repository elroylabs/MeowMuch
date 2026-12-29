import AVFoundation
import SwiftUI

/// The Mirror tab. The camera stays off until you click, and stops when you leave.
struct MirrorView: View {
    @ObservedObject var mirror: MirrorCamera

    var body: some View {
        Group {
            switch mirror.state {
            case .off:
                TabMessage(
                    symbol: "web.camera", title: "Mirror",
                    detail: "Check how you look before a call. Nothing is recorded.",
                    buttonTitle: "Turn on camera", action: mirror.start)
            case .on:
                CameraPreview(session: mirror.session)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .padding(.top, 6)
                    .padding(.bottom, 14)
                    .accessibilityLabel("Camera preview")
            case .denied:
                TabMessage(
                    symbol: "lock.fill", title: "MeowMuch can't use the camera",
                    detail: "Turn MeowMuch on in Privacy & Security › Camera.",
                    buttonTitle: "Open System Settings") { SystemSettings.open("Privacy_Camera") }
            case .noCamera:
                TabMessage(
                    symbol: "web.camera", title: "No camera found",
                    detail: "Connect one, then try again.",
                    buttonTitle: "Try again", action: mirror.start)
            }
        }
        // Runs when you switch tabs and when the island closes.
        .onDisappear(perform: mirror.stop)
    }
}

private struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> NSView {
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        let view = NSView()
        view.layer = layer
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        // Flip it left to right, like a real mirror.
        guard let connection = (view.layer as? AVCaptureVideoPreviewLayer)?.connection,
              connection.isVideoMirroringSupported else { return }
        connection.automaticallyAdjustsVideoMirroring = false
        connection.isVideoMirrored = true
    }
}
