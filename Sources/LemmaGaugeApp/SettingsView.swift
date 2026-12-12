#if os(macOS)
import LemmaGaugeCore
import SwiftUI

struct SettingsView: View {
    @Binding var showWordCountWidget: Bool
    @Binding var showCharacterCountWidget: Bool
    @Binding var storedCharModeRaw: String

    var body: some View {
        Form {
            Section("Menu Bar Widgets") {
                Toggle("Show Word Count Widget (W)", isOn: $showWordCountWidget)
                Toggle("Show Character Count Widget (C)", isOn: $showCharacterCountWidget)
            }

            Section("Counting Rules") {
                Picker("Character Count Mode", selection: $storedCharModeRaw) {
                    Text("Including Spaces & Newlines")
                        .tag(CharacterCountMode.includingWhitespace.rawValue)
                    Text("Excluding Spaces & Newlines")
                        .tag(CharacterCountMode.excludingWhitespace.rawValue)
                }
                .pickerStyle(.radioGroup)
            }
        }
        .formStyle(.grouped)
        .frame(width: 440, height: 240)
        .padding(8)
    }
}
#endif
