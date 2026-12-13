import Testing
@testable import LemmaGaugeCore

@Suite("AppAppearanceMode Light/Dark Toggle Tests")
struct AppAppearanceModeTests {
    @Test("Appearance modes preserve raw values and display titles")
    func rawValuesAndTitles() {
        #expect(AppAppearanceMode.allCases == [.system, .light, .dark])
        #expect(AppAppearanceMode(rawValue: "light") == .light)
        #expect(AppAppearanceMode(rawValue: "dark") == .dark)
        #expect(AppAppearanceMode(rawValue: "system") == .system)
        #expect(AppAppearanceMode.light.displayTitle == "Light Mode")
        #expect(AppAppearanceMode.dark.displayTitle == "Dark Mode")
    }

    @Test("Toggling Light/Dark switches explicitly between Light and Dark, and inverts System mode")
    func toggledLightDarkBehavior() {
        #expect(AppAppearanceMode.light.toggledLightDark(currentSystemIsDark: false) == .dark)
        #expect(AppAppearanceMode.light.toggledLightDark(currentSystemIsDark: true) == .dark)
        #expect(AppAppearanceMode.dark.toggledLightDark(currentSystemIsDark: false) == .light)
        #expect(AppAppearanceMode.dark.toggledLightDark(currentSystemIsDark: true) == .light)
        #expect(AppAppearanceMode.system.toggledLightDark(currentSystemIsDark: true) == .light)
        #expect(AppAppearanceMode.system.toggledLightDark(currentSystemIsDark: false) == .dark)
    }
}
