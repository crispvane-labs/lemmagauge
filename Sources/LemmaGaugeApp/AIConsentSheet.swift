#if os(macOS)
import LemmaGaugeCore
import SwiftUI

/// Explicit third-party AI data-sharing disclosure & opt-in sheet (Apple Guideline 5.1.2(i) & EU AI Act Art. 50).
struct AIConsentSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    let onAccept: () -> Void
    let onDecline: () -> Void

    private var palette: MonochromePalette {
        MonochromePalette(colorScheme: colorScheme)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Image(systemName: "hand.raised.app.fill")
                    .font(.title2)
                    .foregroundStyle(palette.ink)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Third-Party AI Data Consent (Gemini API)")
                        .font(.headline)
                        .foregroundStyle(palette.ink)
                    Text("Required before highlighted text can be sent to Google's Gemini API")
                        .font(.caption)
                        .foregroundStyle(palette.secondaryInk)
                }
            }

            Rectangle()
                .fill(palette.outline)
                .frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(AIConsentState.disclosureBullets.enumerated()), id: \.offset) { index, bullet in
                        HStack(alignment: .top, spacing: 8) {
                            Text("\(index + 1).")
                                .font(.subheadline.weight(.bold).monospacedDigit())
                                .foregroundStyle(palette.secondaryInk)
                                .frame(minWidth: 20, alignment: .trailing)
                            Text(bullet)
                                .font(.subheadline)
                                .foregroundStyle(palette.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(12)
            }
            .frame(maxHeight: 280)
            .monochromeCard(cornerRadius: 10)

            if let termsURL = URL(string: AIConsentState.thirdPartyTermsURLString) {
                Link("Read Google's Gemini API Terms (opens in your browser)", destination: termsURL)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.ink)
                    .underline()
            }

            Rectangle()
                .fill(palette.outline)
                .frame(height: 1)

            HStack {
                Button("Keep Offline-Only") {
                    onDecline()
                }
                .buttonStyle(MonochromeOutlinedButtonStyle())
                .keyboardShortcut(.cancelAction)

                Spacer()

                // Deliberately NOT the default (Return) action: consent to third-party AI sharing must be an
                // explicit, affirmative choice and can never be given by an accidental key press.
                Button("I Understand & Enable Gemini Analysis") {
                    onAccept()
                }
                .buttonStyle(MonochromePrimaryButtonStyle())
            }
        }
        .padding(20)
        .frame(width: 520)
        .background(palette.surface)
        .foregroundStyle(palette.ink)
        .tint(palette.ink)
    }
}
#endif
