import SwiftUI

/// What a tab shows when it's empty or needs something from you.
struct TabMessage: View {
    let symbol: String
    let title: String
    let detail: String
    var buttonTitle: String?
    var action: () -> Void = {}

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 24, weight: .medium))
            Text(title)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
            Text(detail)
                .font(.system(size: 11, design: .rounded))
                .multilineTextAlignment(.center)
                .opacity(0.7)
            if let buttonTitle {
                PillButton(title: buttonTitle, action: action).padding(.top, 4)
            }
        }
        .foregroundStyle(.white.opacity(0.6))
        .padding(.horizontal, 40)
    }
}

/// A small rounded button, used across the tabs.
struct PillButton: View {
    let title: String
    var color = Color.white
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(color)
                .padding(.horizontal, 12)
                .frame(height: 24)
                .background(Capsule().fill(color.opacity(0.2)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// The little x that removes something from a list.
struct RemoveButton: View {
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.7), .black.opacity(0.6))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }
}
