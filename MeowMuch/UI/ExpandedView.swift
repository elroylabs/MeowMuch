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
            HStack(spacing: 4) {
                ForEach(IslandTab.left, content: tabButton)
                Spacer(minLength: notch.width + 20)
                ForEach(IslandTab.right, content: tabButton)
                if model.appModel.showsPet { PetButton(appModel: model.appModel) }
                HeaderButton(symbol: "gearshape.fill", label: "Settings", color: iconColor, action: model.openSettings)
                    .overlay(alignment: .topTrailing) {
                        if model.appModel.updates.showsDot {
                            Circle().fill(.red).frame(width: 6, height: 6).offset(x: -4, y: 1)
                                .accessibilityLabel("Update available")
                        }
                    }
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
                    ClockView(model: model)
                        .transition(tabTransition)
                case .assistant:
                    AssistantView(assistant: model.appModel.assistant)
                        .transition(tabTransition)
                case .calendar:
                    CalendarView(calendar: model.appModel.calendar)
                        .transition(tabTransition)
                case .todos:
                    TodoView(todos: model.appModel.todos, onTyping: model.setTyping, onEscape: model.close)
                        .transition(tabTransition)
                case .files:
                    FilesView(tray: model.appModel.tray, onSend: model.close)
                        .transition(tabTransition)
                case .clipboard:
                    ClipboardView(clipboard: model.appModel.clipboard)
                        .transition(tabTransition)
                case .mirror:
                    MirrorView(mirror: model.appModel.mirror)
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

    private var iconColor: Color { model.appModel.iconColor.visible }

    private func tabButton(_ tab: IslandTab) -> some View {
        HeaderButton(symbol: tab.symbol, label: tab.title, color: iconColor, isSelected: model.selectedTab == tab) {
            model.select(tab)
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
    let color: Color
    var isSelected = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(color)
                // Fade the whole icon: fading its color leaves some symbols brighter.
                .opacity(isSelected ? 1 : 0.65)
                .frame(width: 30, height: 22)
                .background(Capsule().fill(color.opacity(isSelected ? 0.18 : 0)))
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
