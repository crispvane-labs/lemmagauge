#if os(macOS)
import LemmaGaugeCore
import SwiftUI

/// Explicit third-party AI data-sharing disclosure & opt-in sheet (Apple Guideline 5.1.2(i) & EU AI Act Art. 50).
struct AIConsentSheet: View {
    let onAccept: () -> Void
    let onDecline: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Image(systemName: "hand.raised.app.fill")
                    .font(.title2)
                    .foregroundStyle(.blue)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Third-Party AI Data Consent (Gemini API)")
                        .font(.headline)
                    Text("Required before highlighted text can be sent to Google's Gemini API")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(AIConsentState.disclosureBullets.enumerated()), id: \.offset) { index, bullet in
                    HStack(alignment: .top, spacing: 8) {
                        Text("\(index + 1).")
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(minWidth: 20, alignment: .trailing)
                        Text(bullet)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            Divider()

            HStack {
                Button("Keep Offline-Only") {
                    onDecline()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button("I Understand & Enable Gemini Analysis") {
                    onAccept()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 500)
    }
}
#endif
