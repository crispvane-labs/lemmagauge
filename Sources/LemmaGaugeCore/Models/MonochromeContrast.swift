import Foundation

/// WCAG 2.x relative-luminance and contrast-ratio maths for greyscale colours (0 = black, 1 = white, sRGB).
public enum WCAGContrast {
    public static func relativeLuminance(gray: Double) -> Double {
        let channel = min(max(gray, 0), 1)
        return channel <= 0.04045
            ? channel / 12.92
            : pow((channel + 0.055) / 1.055, 2.4)
    }

    /// Contrast ratio between two opaque greys (always >= 1).
    public static func ratio(_ first: Double, _ second: Double) -> Double {
        let lighter = max(relativeLuminance(gray: first), relativeLuminance(gray: second))
        let darker = min(relativeLuminance(gray: first), relativeLuminance(gray: second))
        return (lighter + 0.05) / (darker + 0.05)
    }

    /// The opaque grey that results from drawing `foreground` at `opacity` over `background`.
    public static func composite(foreground: Double, opacity: Double, over background: Double) -> Double {
        let alpha = min(max(opacity, 0), 1)
        return foreground * alpha + background * (1 - alpha)
    }
}

/// Single source of truth for LemmaGauge's strict Black/White palette. The SwiftUI theme reads these
/// numbers, and the unit tests assert the WCAG 2.2 AA thresholds against the very same numbers:
/// - 1.4.3 Contrast (Minimum): text >= 4.5:1 (this palette keeps body and secondary text >= 7:1)
/// - 1.4.11 Non-text Contrast: input/control boundaries >= 3:1 against adjacent surfaces
public struct MonochromeSpec: Sendable, Equatable {
    public let surface: Double
    public let elevatedSurface: Double
    public let ink: Double
    public let secondaryInk: Double
    public let outlineOpacity: Double
    public let strongOutlineOpacity: Double

    public static let light = MonochromeSpec(
        surface: 1.0,
        elevatedSurface: 0.97,
        ink: 0.0,
        secondaryInk: 0.28,
        outlineOpacity: 0.50,
        strongOutlineOpacity: 0.75
    )

    public static let dark = MonochromeSpec(
        surface: 0.0,
        elevatedSurface: 0.08,
        ink: 1.0,
        secondaryInk: 0.78,
        outlineOpacity: 0.45,
        strongOutlineOpacity: 0.80
    )

    /// Effective grey of the standard outline when drawn over `background`.
    public func outlineGray(over background: Double) -> Double {
        WCAGContrast.composite(foreground: ink, opacity: outlineOpacity, over: background)
    }

    /// Effective grey of the high-emphasis outline when drawn over `background`.
    public func strongOutlineGray(over background: Double) -> Double {
        WCAGContrast.composite(foreground: ink, opacity: strongOutlineOpacity, over: background)
    }
}
