import SwiftUI

/// Root SwiftUI view inside the panel. It draws the black island, top-centered,
/// and swaps its content by presentation state.
struct IslandRootView: View {
    @ObservedObject var model: IslandViewModel
    @State private var confettiStart: Date?
    @State private var isFileOver = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The timer or AI task that just finished, if the cat should throw confetti for it.
    private var celebrationID: String? {
        guard model.appModel.showsPet else { return nil }
        if model.appModel.countdown.state == .finished { return "timer" }
        guard let session = model.appModel.assistant.urgent,
              session.state == .finished else { return nil }
        return session.id
    }

    var body: some View {
        let size = model.islandSize
        let shape = NotchShape(topRadius: model.topRadius, bottomRadius: model.bottomRadius)
        let expanded = model.presentation == .expanded

        ZStack(alignment: .top) {
            shape
                .fill(.black)
                .shadow(color: .black.opacity(expanded ? 0.45 : 0), radius: 12, y: 6)

            content
                .frame(width: size.width, height: size.height, alignment: .top)
                .clipShape(shape)
        }
        .frame(width: size.width, height: size.height)
        .overlay { BatteryWarningOutline(battery: model.appModel.battery, shape: shape) }
        .contentShape(shape)
        .onTapGesture { model.handleClick() }
        // Files dropped anywhere on the island go in the tray, except on AirDrop.
        .onDrop(of: [.fileURL], isTargeted: $isFileOver) { providers in
            FileDrop.load(providers) { files in
                withAnimation(IslandMetrics.spring) { model.appModel.tray.add(files) }
            }
        }
        .onChange(of: isFileOver) { _, isFileOver in
            if isFileOver { model.fileDragEntered() } else { model.fileDragExited() }
        }
        .animation(IslandMetrics.spring, value: model.presentation)
        .animation(IslandMetrics.spring, value: size)
        // Pin the island to the top center of the (larger) panel.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background {
            // Behind the island, so the pieces fall out from under it.
            if let confettiStart {
                ConfettiView(start: confettiStart, islandSize: size).id(confettiStart)
            }
        }
        .task(id: celebrationID) {
            confettiStart = nil
            guard celebrationID != nil, !reduceMotion, !model.isExpanded else { return }
            confettiStart = Date()
            try? await Task.sleep(for: .seconds(ConfettiView.duration))
            guard !Task.isCancelled else { return }
            confettiStart = nil
        }
        .preferredColorScheme(.dark)
        .environment(\.catBreed, model.appModel.catBreed)
    }

    @ViewBuilder
    private var content: some View {
        switch model.presentation {
        case .idle:
            if model.appModel.showsPet {
                SleepingPetWings(notchSize: model.geometry.notchSize)
                    .transition(.islandContent)
            } else {
                Color.clear
            }
        case .compact(let activity):
            VStack(spacing: 0) {
                CompactView(
                    activity: activity,
                    notchSize: model.geometry.notchSize,
                    appModel: model.appModel)
                    .id(activity)
                    .transition(.islandContent)
                if let session = model.appModel.assistant.featured {
                    AssistantProgressBar(session: session, height: 3)
                        .padding(.horizontal, 18)
                        .padding(.top, 1)
                        .transition(.opacity)
                }
            }
            .transition(.islandContent)
        case .expanded:
            ExpandedView(model: model)
                .transition(.islandContent)
        }
    }
}

extension AnyTransition {
    /// Content fades and un-blurs in slightly after the shape starts growing,
    /// and fades out quickly when collapsing.
    static var islandContent: AnyTransition {
        .asymmetric(
            insertion: .opacity
                .combined(with: .scale(scale: 0.92, anchor: .top))
                .animation(IslandMetrics.spring.delay(0.06)),
            removal: .opacity.animation(.easeOut(duration: 0.12)))
    }
}
