#if os(macOS)
import AppKit
import LemmaGaugeCore
import SwiftUI

struct MenuBarWidgetPopover: View {
    let viewModel: LemmaGaugeViewModel
    @Binding var showWordCountWidget: Bool
    @Binding var showCharacterCountWidget: Bool
    let onOpenMainWindow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("LemmaGauge")
                .font(.headline)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Word Count")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(viewModel.report.wordCount)")
                        .font(.body.weight(.semibold).monospacedDigit())
                }
                HStack {
                    Text("Character Count")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(viewModel.report.displayedCharacterCount)")
                        .font(.body.weight(.semibold).monospacedDigit())
                }
            }

            Divider()

            Button {
                onOpenMainWindow()
            } label: {
                Label("Open Report Window", systemImage: "macwindow")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.regular)

            Divider()

            Toggle("Word Count Widget", isOn: $showWordCountWidget)
            Toggle("Character Count Widget", isOn: $showCharacterCountWidget)

            Divider()

            HStack {
                SettingsLink {
                    Text("Settings…")
                }
                .buttonStyle(.borderless)

                Spacer()

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.borderless)
                .keyboardShortcut("q")
            }
        }
        .padding(14)
        .frame(width: 240)
    }
}
#endif
