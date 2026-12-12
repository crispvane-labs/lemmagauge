#if os(macOS)
import SwiftUI

/// Adaptive strict Black/White monochrome theme for Light and Dark modes
/// with crisp high-contrast outlines for WCAG 2.2 AA/AAA readability.
struct MonochromePalette {
    let colorScheme: ColorScheme

    /// Primary window/card surface: pure white in Light Mode, pure black in Dark Mode.
    var surface: Color {
        colorScheme == .dark ? .black : .white
    }

    /// Subtle elevated surface for nested inputs/containers while staying strictly monochrome.
    var elevatedSurface: Color {
        colorScheme == .dark ? Color(white: 0.08) : Color(white: 0.97)
    }

    /// Primary ink: pure black in Light Mode, pure white in Dark Mode.
    var ink: Color {
        colorScheme == .dark ? .white : .black
    }

    /// Secondary ink with high contrast (>= 7:1) in both Light and Dark modes.
    var secondaryInk: Color {
        colorScheme == .dark ? Color(white: 0.78) : Color(white: 0.28)
    }

    /// Standard readable outline for cards, inputs, and dividers.
    var outline: Color {
        colorScheme == .dark ? Color.white.opacity(0.35) : Color.black.opacity(0.30)
    }

    /// High-emphasis outline for banners, active status pills, and primary controls.
    var strongOutline: Color {
        colorScheme == .dark ? Color.white.opacity(0.80) : Color.black.opacity(0.75)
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
    var cornerRadius: CGFloat = 8

    func body(content: Content) -> some View {
        let palette = MonochromePalette(colorScheme: colorScheme)
        content
            .background(
                palette.elevatedSurface,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(palette.outline, lineWidth: 1.0)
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
