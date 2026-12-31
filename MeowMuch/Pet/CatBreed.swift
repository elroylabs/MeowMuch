import SwiftUI

/// The cats to pick from in Settings.
enum CatBreed: String, CaseIterable, Identifiable {
    case orangeTabby, siamese, calico, tuxedo, britishShorthair, scottishFold

    var id: String { rawValue }

    var title: String {
        switch self {
        case .orangeTabby: "Orange tabby"
        case .siamese: "Siamese"
        case .calico: "Calico"
        case .tuxedo: "Tuxedo"
        case .britishShorthair: "British Shorthair"
        case .scottishFold: "Scottish Fold"
        }
    }

    var coat: CatCoat {
        switch self {
        case .orangeTabby:
            CatCoat(furTop: 0xFFBD66, furBottom: 0xED802E, light: 0xFFF5E6, stripes: 0xC25C1A)
        case .siamese:
            CatCoat(
                furTop: 0xFBF0DD, furBottom: 0xE3CBA8, light: 0xFFF8EC,
                points: 0x6B4636, eyes: 0x6FC3FF, eyeLines: 0xF3DFC2)
        case .calico:
            CatCoat(
                furTop: 0xFFFBF4, furBottom: 0xEDE2D6, light: 0xFFFFFF,
                patches: .init(first: 0xF0893A, second: 0x4A3B38), eyes: 0x9CCB5A)
        case .tuxedo:
            // Not quite black, or it would vanish into the notch.
            CatCoat(
                furTop: 0x6A6D7A, furBottom: 0x41434E, light: 0xFFFFFF,
                eyes: 0xF5D04C, eyeLines: 0xF1F1F5)
        case .britishShorthair:
            CatCoat(furTop: 0xA9B7CB, furBottom: 0x75859F, light: 0xC3CEDD, eyes: 0xFFB02E)
        case .scottishFold:
            CatCoat(
                furTop: 0xE4DDD6, furBottom: 0xB3A79C, light: 0xFFFAF4, stripes: 0x85776C,
                eyes: 0xE8B04A, hasFoldedEars: true)
        }
    }
}

/// A cat's colors and markings.
struct CatCoat {
    struct Patches {
        let first: Color, second: Color

        init(first: UInt32, second: UInt32) {
            self.first = Color(rgb: first)
            self.second = Color(rgb: second)
        }
    }

    let fur: Gradient
    /// The muzzle, chest and paws.
    let light: Color
    let stripes: Color?
    /// A darker face, ears, paws and tail.
    let points: Color?
    let patches: Patches?
    /// Nil for plain dark eyes.
    let eyes: Color?
    /// Closed eyes and eyebrows, which need to stand out from the face.
    let eyeLines: Color
    let hasFoldedEars: Bool

    init(
        furTop: UInt32, furBottom: UInt32, light: UInt32, stripes: UInt32? = nil,
        points: UInt32? = nil, patches: Patches? = nil, eyes: UInt32? = nil,
        eyeLines: UInt32 = 0x2B1A14, hasFoldedEars: Bool = false
    ) {
        fur = Gradient(colors: [Color(rgb: furTop), Color(rgb: furBottom)])
        self.light = Color(rgb: light)
        self.stripes = stripes.map(Color.init(rgb:))
        self.points = points.map(Color.init(rgb:))
        self.patches = patches
        self.eyes = eyes.map(Color.init(rgb:))
        self.eyeLines = Color(rgb: eyeLines)
        self.hasFoldedEars = hasFoldedEars
    }
}

private extension Color {
    /// From 0xRRGGBB.
    init(rgb: UInt32) {
        self.init(
            red: Double(rgb >> 16 & 0xFF) / 255, green: Double(rgb >> 8 & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255)
    }
}

private struct CatBreedKey: EnvironmentKey {
    static let defaultValue = CatBreed.orangeTabby
}

extension EnvironmentValues {
    /// Which cat every `PetView` inside draws.
    var catBreed: CatBreed {
        get { self[CatBreedKey.self] }
        set { self[CatBreedKey.self] = newValue }
    }
}
