import SwiftUI

/// Root SwiftUI view inside the panel. It draws the black island, top-centered,
/// and swaps its content by presentation state.
struct IslandRootView: View {
    @ObservedObject var model: IslandViewModel
    @State private var confettiStart: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The Claude task that finished moments ago, if the cat should throw confetti for it.
    private var finishedTaskID: String? {
        guard model.appModel.showsPet, let session = model.appModel.claude.urgent,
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
        .contentShape(shape)
        .onTapGesture { model.handleClick() }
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
        .task(id: finishedTaskID) {
            confettiStart = nil
            guard finishedTaskID != nil, !reduceMotion, !model.isExpanded else { return }
            confettiStart = Date()
            try? await Task.sleep(for: .seconds(ConfettiView.duration))
            guard !Task.isCancelled else { return }
            confettiStart = nil
        }
        .preferredColorScheme(.dark)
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
                if let session = model.appModel.claude.featured {
                    ClaudeProgressBar(session: session, height: 3)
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
