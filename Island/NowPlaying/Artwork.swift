import AppKit
import SwiftUI

/// Decoded album art plus the color used to tint the island.
struct Artwork {
    let image: NSImage
    let tint: Color

    /// Decodes at a modest size, since the island never shows art very large.
    init?(data: Data) {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 320,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        image = NSImage(cgImage: cgImage, size: .zero)
        tint = Self.dominantColor(of: cgImage)
    }

    /// Finds the most common vivid color: shrink the image, sort its pixels into 12
    /// hue groups weighted by how colorful they are, and average the biggest group.
    private static func dominantColor(of image: CGImage) -> Color {
        let side = 24
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: side, height: side,
                bitsPerComponent: 8, bytesPerRow: side * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { return .gray }

        var groups = [(weight: Double, r: Double, g: Double, b: Double)](
            repeating: (0, 0, 0, 0), count: 12)
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let r = Double(pixels[i]) / 255
            let g = Double(pixels[i + 1]) / 255
            let b = Double(pixels[i + 2]) / 255
            let high = max(r, g, b)
            let range = high - min(r, g, b)
            guard range > 0.08 else { continue }  // nearly gray

            var hue: Double  // 0 to 6 around the color wheel
            if high == r { hue = (g - b) / range } else if high == g { hue = (b - r) / range + 2 } else { hue = (r - g) / range + 4 }
            if hue < 0 { hue += 6 }

            let index = Int(hue * 2) % 12
            groups[index].weight += range
            groups[index].r += r * range
            groups[index].g += g * range
            groups[index].b += b * range
        }

        // A few stray colored pixels don't count: treat the cover as black and white.
        guard let best = groups.max(by: { $0.weight < $1.weight }),
              best.weight > Double(side * side) * 0.01 else { return .gray }

        // Brighten dark colors so they show up on black.
        let r = best.r / best.weight, g = best.g / best.weight, b = best.b / best.weight
        let boost = max(1, 0.75 / max(r, g, b))
        return Color(.sRGB, red: r * boost, green: g * boost, blue: b * boost)
    }
}
