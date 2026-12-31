import SwiftUI

/// A red glow around the island that lights up and fades each time the battery monitor
/// flashes. It only animates during a flash, so it doesn't drain the battery itself.
struct BatteryWarningOutline: View {
    @ObservedObject var battery: BatteryMonitor
    var shape: NotchShape

    var body: some View {
        var outline = shape
        outline.isOutline = true
        return outline
            // Half of the line is behind a real notch, so it's wider than it looks.
            .stroke(.red, style: StrokeStyle(lineWidth: 4, lineJoin: .round))
            .shadow(color: .red.opacity(0.9), radius: 5)
            .keyframeAnimator(initialValue: 0.0, trigger: battery.flashCount) { content, opacity in
                content.opacity(opacity)
            } keyframes: { _ in
                KeyframeTrack {
                    LinearKeyframe(1, duration: 0.3, timingCurve: .easeOut)
                    LinearKeyframe(1, duration: 0.6)
                    LinearKeyframe(0, duration: 0.7, timingCurve: .easeInOut)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The Battery tab in Settings. Turning the warning on, or letting go of the slider, flashes
/// the notch once as a preview.
struct BatteryTab: View {
    @ObservedObject var battery: BatteryMonitor

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $battery.announcesCharger) {
                    Text("Charger notice")
                    Text("Shows the battery level when you plug in or unplug.")
                }
            }
            Section {
                warning
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private var warning: some View {
        Toggle(isOn: Binding(get: { battery.warnsWhenLow }, set: turn)) {
            Text("Low battery warning")
            Text("Outlines the notch in red every 5 seconds until you plug in.")
        }
        if battery.warnsWhenLow {
            LabeledContent("Warn at") {
                HStack {
                    Slider(value: level, in: range, step: 5) { isDragging in
                        if !isDragging { battery.flash() }
                    }
                    .labelsHidden()
                    .accessibilityLabel("Battery level to warn at")
                    .accessibilityValue("\(battery.warningLevel)%")
                    Text("\(battery.warningLevel)%")
                        .monospacedDigit()
                        .frame(width: 56, alignment: .trailing)
                }
            }
        }
    }

    private func turn(_ isOn: Bool) {
        battery.warnsWhenLow = isOn
        if isOn { battery.flash() }
    }

    private var level: Binding<Double> {
        Binding(get: { Double(battery.warningLevel) }, set: { battery.warningLevel = Int($0.rounded()) })
    }

    private var range: ClosedRange<Double> {
        Double(BatteryMonitor.warningLevels.lowerBound)...Double(BatteryMonitor.warningLevels.upperBound)
    }
}
