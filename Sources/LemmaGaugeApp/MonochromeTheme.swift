#if os(macOS)
import LemmaGaugeCore
import SwiftUI

/// Adaptive strict Black/White monochrome theme for Light and Dark modes
/// with crisp high-contrast outlines for WCAG 2.2 AA/AAA readability.
struct MonochromePalette {
    let colorScheme: ColorScheme

    /// Numeric palette shared with the unit tests that assert the WCAG 2.2 AA contrast thresholds.
    private var spec: MonochromeSpec {
        colorScheme == .dark ? .dark : .light
    }

    /// Primary window/card surface: pure white in Light Mode, pure black in Dark Mode.
    var surface: Color {
        Color(white: spec.surface)
    }

    /// Subtle elevated surface for nested inputs/containers while staying strictly monochrome.
    var elevatedSurface: Color {
        Color(white: spec.elevatedSurface)
    }

    /// Primary ink: pure black in Light Mode, pure white in Dark Mode.
    var ink: Color {
        Color(white: spec.ink)
    }

    /// Secondary ink with high contrast (>= 7:1) in both Light and Dark modes.
    var secondaryInk: Color {
        Color(white: spec.secondaryInk)
    }

    /// Standard outline for cards, inputs, and dividers (>= 3:1 against adjacent surfaces, WCAG 1.4.11).
    var outline: Color {
        Color(white: spec.ink).opacity(spec.outlineOpacity)
    }

    /// High-emphasis outline for banners, active status pills, and primary controls.
    var strongOutline: Color {
        Color(white: spec.ink).opacity(spec.strongOutlineOpacity)
    }
}

struct MonochromeCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = 12
    var emphasized: Bool = false

    func body(content: Content) -> some View {
        let palette = MonochromePalette(colorScheme: colorScheme)
        content
            .background(
                palette.surface,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        emphasized ? palette.strongOutline : palette.outline,
                        lineWidth: emphasized ? 1.5 : 1.0
                    )
            )
    }
}

struct MonochromeInputOutlineModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var containsFocus: Bool
    var cornerRadius: CGFloat = 8

    func body(content: Content) -> some View {
        let palette = MonochromePalette(colorScheme: colorScheme)
        content
            // Plain-style text fields draw no focus ring of their own: thicken the outline while the field
            // inside has keyboard focus so the focus position is always visible (WCAG 2.4.7).
            .focused($containsFocus)
            .background(
                palette.elevatedSurface,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        containsFocus ? palette.ink : palette.outline,
                        lineWidth: containsFocus ? 2.0 : 1.0
                    )
            )
    }
}

struct MonochromeBadgeModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var filled: Bool = false

    func body(content: Content) -> some View {
        let palette = MonochromePalette(colorScheme: colorScheme)
        content
            .foregroundStyle(filled ? palette.surface : palette.ink)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                filled ? palette.ink : palette.surface,
                in: Capsule()
            )
            .overlay(
                Capsule()
                    .strokeBorder(palette.strongOutline, lineWidth: 1.0)
            )
    }
}

/// High-contrast monochrome primary button (black fill/white text in Light Mode; white fill/black text in Dark Mode).
struct MonochromePrimaryButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let palette = MonochromePalette(colorScheme: colorScheme)
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(palette.surface)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                palette.ink.opacity(configuration.isPressed ? 0.78 : (isEnabled ? 1.0 : 0.40)),
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(palette.strongOutline, lineWidth: 1.0)
            )
    }
}

/// High-contrast monochrome outlined secondary button.
struct MonochromeOutlinedButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let palette = MonochromePalette(colorScheme: colorScheme)
        configuration.label
            .font(.subheadline.weight(.medium))
            .foregroundStyle(palette.ink.opacity(isEnabled ? 1.0 : 0.45))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                configuration.isPressed ? palette.elevatedSurface : palette.surface,
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(palette.strongOutline.opacity(isEnabled ? 1.0 : 0.40), lineWidth: 1.0)
            )
    }
}

extension View {
    func monochromeCard(cornerRadius: CGFloat = 12, emphasized: Bool = false) -> some View {
        modifier(MonochromeCardModifier(cornerRadius: cornerRadius, emphasized: emphasized))
    }

    func monochromeInputOutline(cornerRadius: CGFloat = 8) -> some View {
        modifier(MonochromeInputOutlineModifier(cornerRadius: cornerRadius))
    }

    func monochromeBadge(filled: Bool = false) -> some View {
        modifier(MonochromeBadgeModifier(filled: filled))
    }
}
#endif
