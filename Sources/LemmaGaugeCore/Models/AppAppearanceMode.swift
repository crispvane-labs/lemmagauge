import Foundation

/// Persisted appearance mode controlling LemmaGauge's strict Black/White Light & Dark modes.
public enum AppAppearanceMode: String, Codable, Sendable, CaseIterable, Identifiable, Equatable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .system:
            return "System Default"
        case .light:
            return "Light Mode"
        case .dark:
            return "Dark Mode"
        }
    }

    /// Computes the opposite Light/Dark mode when toggling directly from the menu bar.
    public func toggledLightDark(currentSystemIsDark: Bool) -> AppAppearanceMode {
        switch self {
        case .light:
            return .dark
        case .dark:
            return .light
        case .system:
            return currentSystemIsDark ? .light : .dark
        }
    }
}
