import AppKit
import SwiftUI

/// The color of the buttons along the top of the open island.
struct IconColor: Equatable {
    static let white = IconColor(red: 1, green: 1, blue: 1)

    let red, green, blue: Double

    init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    init(_ color: Color) {
        let color = NSColor(color).usingColorSpace(.sRGB) ?? .white
        // Wide-gamut colors can fall slightly outside 0 to 1.
        func clamp(_ value: CGFloat) -> Double { min(max(Double(value), 0), 1) }
        self.init(
            red: clamp(color.redComponent), green: clamp(color.greenComponent),
            blue: clamp(color.blueComponent))
    }

    /// Exactly what was picked.
    var picked: Color { Color(.sRGB, red: red, green: green, blue: blue) }

    /// What to draw with. Dark colors get lighter, or they'd vanish on the black island.
    var visible: Color {
        // How bright a color looks: green counts most, blue least.
        let brightness = 0.21 * red + 0.72 * green + 0.07 * blue
        let least = 0.4
        guard brightness < least else { return picked }
        let mix = (least - brightness) / (1 - brightness)
        func lighten(_ value: Double) -> Double { value + (1 - value) * mix }
        return Color(.sRGB, red: lighten(red), green: lighten(green), blue: lighten(blue))
    }

    // MARK: - Saving, as "#RRGGBB"

    var hex: String {
        func part(_ value: Double) -> Int { Int((value * 255).rounded()) }
        return String(format: "#%02X%02X%02X", part(red), part(green), part(blue))
    }

    init?(hex: String) {
        guard hex.count == 7, hex.hasPrefix("#"), let value = Int(hex.dropFirst(), radix: 16), value >= 0
        else { return nil }
        self.init(
            red: Double(value >> 16) / 255, green: Double(value >> 8 & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255)
    }
}
