import SwiftUI

/// The expanded island: a tab row beside the notch, then the selected tab's content.
struct ExpandedView: View {
    @ObservedObject var model: IslandViewModel

    private var tabTransition: TabTransition {
        TabTransition { [model] in model.movedForward }
    }

    var body: some View {
        let size = IslandMetrics.expandedSize(for: model.geometry)
        let notch = model.geometry.notchSize

        VStack(spacing: 0) {
            // Header row, level with the notch. Controls go only on the sides.
            HStack(spacing: 6) {
                ForEach(IslandTab.allCases) { tab in
                    HeaderButton(
                        symbol: tab.symbol, label: tab.title, isSelected: model.selectedTab == tab
                    ) {
                        model.select(tab)
                    }
                }
                Spacer(minLength: notch.width + 20)
                if model.appModel.showsPet { PetButton(appModel: model.appModel) }
                HeaderButton(symbol: "gearshape.fill", label: "Settings", action: model.openSettings)
            }
            .padding(.horizontal, 22)
            .frame(height: notch.height)

            // Selected tab.
            ZStack {
                switch model.selectedTab {
                case .music:
                    MusicView(nowPlaying: model.appModel.nowPlaying) { model.artworkFrame = $0 }
                        .transition(tabTransition)
                case .stopwatch:
                    StopwatchView(stopwatch: model.appModel.stopwatch)
                        .transition(tabTransition)
                case .claude:
                    ClaudeView(claude: model.appModel.claude)
                        .transition(tabTransition)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: size.width, height: size.height)
        .background {
            if model.selectedTab == .music {
                ArtworkGlow(nowPlaying: model.appModel.nowPlaying)
                    .transition(.opacity)
            }
        }
    }
}

/// Slides tabs along the row, the way the swipe or click went.
private struct TabTransition: Transition {
    /// Read while the change happens: the leaving tab was drawn before we knew the direction.
    let movesForward: @MainActor () -> Bool

    func body(content: Content, phase: TransitionPhase) -> some View {
        let direction: CGFloat = movesForward() ? 1 : -1
        content
            .offset(x: -phase.value * direction * 70)
            .opacity(phase.isIdentity ? 1 : 0)
    }
}

/// A small button beside the notch: a tab, or the settings gear.
private struct HeaderButton: View {
    let symbol: String
    let label: String
    var isSelected = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 30, height: 22)
                .background(Capsule().fill(.white.opacity(isSelected ? 0.18 : 0)))
                .foregroundStyle(.white.opacity(isSelected ? 1 : 0.55))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }
}

/// A soft light in the album art's color. It fades out toward the top, where the
/// island has to stay pure black to blend in with the notch.
private struct ArtworkGlow: View {
    @ObservedObject var nowPlaying: NowPlayingModel

    var body: some View {
        RadialGradient(
            colors: [(nowPlaying.artwork?.tint ?? .clear).opacity(0.45), .clear],
            center: UnitPoint(x: 0.17, y: 0.65),
            startRadius: 0,
            endRadius: 330)
            .mask(LinearGradient(
                stops: [.init(color: .clear, location: 0.15), .init(color: .black, location: 0.5)],
                startPoint: .top, endPoint: .bottom))
            .animation(.easeInOut(duration: 0.5), value: nowPlaying.artwork?.tint)
            .allowsHitTesting(false)
    }
}
