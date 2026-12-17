#if os(macOS)
import AppKit
import LemmaGaugeCore
import SwiftUI

struct MenuBarWidgetPopover: View {
    @Environment(\.colorScheme) private var colorScheme
    let viewModel: LemmaGaugeViewModel
    let shortcutStore: ShortcutPreferencesStore
    @Binding var showWordCountWidget: Bool
    @Binding var showCharacterCountWidget: Bool
    let onOpenMainWindow: () -> Void

    private var palette: MonochromePalette {
        MonochromePalette(colorScheme: colorScheme)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("LemmaGauge")
                .font(.headline)
                .foregroundStyle(palette.ink)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Word Count")
                        .foregroundStyle(palette.secondaryInk)
                    Spacer()
                    Text("\(viewModel.report.wordCount)")
                        .font(.body.weight(.bold).monospacedDigit())
                        .foregroundStyle(palette.ink)
                }
                HStack {
                    Text("Character Count")
                        .foregroundStyle(palette.secondaryInk)
                    Spacer()
                    Text("\(viewModel.report.displayedCharacterCount)")
                        .font(.body.weight(.bold).monospacedDigit())
                        .foregroundStyle(palette.ink)
                }
            }
            .padding(10)
            .monochromeCard(cornerRadius: 8)

            Button {
                onOpenMainWindow()
            } label: {
                Label("Open Report Window", systemImage: "macwindow")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(MonochromePrimaryButtonStyle())

            Rectangle()
                .fill(palette.outline)
                .frame(height: 1)

            Toggle("Word Count Widget", isOn: $showWordCountWidget)
            Toggle("Character Count Widget", isOn: $showCharacterCountWidget)

            Rectangle()
                .fill(palette.outline)
                .frame(height: 1)

            HStack {
                SettingsLink {
                    Text("Settings…")
                }
                .buttonStyle(MonochromeOutlinedButtonStyle())

                Spacer()

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(MonochromeOutlinedButtonStyle())
                .optionalKeyboardShortcut(shortcutStore.binding(for: .quitLemmaGauge))
            }
        }
        .padding(14)
        .frame(width: 250)
        .background(palette.surface)
        .foregroundStyle(palette.ink)
        .tint(palette.ink)
    }
}
#endif
