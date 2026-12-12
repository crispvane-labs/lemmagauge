#if os(macOS)
import AppKit
import LemmaGaugeCore
import SwiftUI

struct MainReportView: View {
    @Bindable var viewModel: LemmaGaugeViewModel
    let captureCoordinator: SelectionCaptureCoordinator
    let geminiSettings: GeminiSettingsController
    @State private var copiedConfirmation = false

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    captureStatusBanner
                    fixedTopMetricsCard
                    liveInputCard
                    dynamicReportSections
                }
                .padding(20)
            }
        }
        .frame(minWidth: 520, minHeight: 480)
    }

    private var headerBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("LemmaGauge")
                    .font(.headline)
                HStack(spacing: 6) {
                    Text("Source: \(viewModel.activeCaptureChannel.rawValue)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if viewModel.isAnalyzingWithAI {
                        ProgressView()
                            .controlSize(.mini)
                        Text("Analyzing with Gemini…")
                            .font(.caption)
                            .foregroundStyle(.blue)
                    } else {
                        Text("· AI: \(geminiSettings.readinessSummary)")
                            .font(.caption)
                            .foregroundStyle(geminiSettings.isAIAnalysisEnabled ? .green : .secondary)
                    }
                    if let statusMessage = viewModel.captureStatusMessage ?? viewModel.aiStatusMessage {
                        Text("· \(statusMessage)")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
            }

            Spacer()

            Button {
                viewModel.isLiveCapturePaused.toggle()
            } label: {
                Label(
                    viewModel.isLiveCapturePaused ? "Resume Sync" : "Pause Sync",
                    systemImage: viewModel.isLiveCapturePaused ? "play.fill" : "pause.fill"
                )
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)
            .accessibilityLabel(viewModel.isLiveCapturePaused ? "Resume live text capture" : "Pause live text capture")

            Button {
                let pasteboard = NSPasteboard.general
                pasteboard.clearContents()
                pasteboard.setString(viewModel.report.formattedNumberedReport(), forType: .string)
                copiedConfirmation = true
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(1.5))
                    copiedConfirmation = false
                }
            } label: {
                Label(
                    copiedConfirmation ? "Copied" : "Copy Report",
                    systemImage: copiedConfirmation ? "checkmark" : "doc.on.doc"
                )
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)
            .accessibilityLabel("Copy numbered statistical report")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    @ViewBuilder
    private var captureStatusBanner: some View {
        #if !MAC_APP_STORE
        if captureCoordinator.enableAccessibilityTracking && !captureCoordinator.isAccessibilityTrusted {
            HStack(spacing: 12) {
                Image(systemName: "hand.raised.fill")
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Enable Live Highlight Tracking Across Apps")
                        .font(.subheadline.weight(.semibold))
                    Text("Grant macOS Accessibility access so highlighting text in any app updates both menu bar widgets automatically, or use Opt-In Clipboard Watch in Settings.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Grant Access…") {
                    captureCoordinator.requestAccessibilityPermission()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
            .padding(12)
            .background(.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(.orange.opacity(0.35), lineWidth: 0.75)
            )
        }
        #endif
    }

    /// Fixed Top Row 1 (Word Count) and Fixed Top Row 2 (Character Count).
    private var fixedTopMetricsCard: some View {
        VStack(spacing: 0) {
            metricRow(
                title: "Word Count",
                value: "\(viewModel.report.wordCount)",
                subtitle: "Fixed Row 1 · Live On-Device",
                accessibilityIdentifier: "fixed-row-word-count"
            )
            Divider()
            metricRow(
                title: "Character Count",
                value: "\(viewModel.report.displayedCharacterCount)",
                subtitle: viewModel.characterCountMode == .includingWhitespace
                    ? "Fixed Row 2 · Including Spaces"
                    : "Fixed Row 2 · Excluding Spaces",
                accessibilityIdentifier: "fixed-row-character-count"
            )
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.separator, lineWidth: 0.75)
        )
    }

    private func metricRow(
        title: String,
        value: String,
        subtitle: String,
        accessibilityIdentifier: String
    ) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.title3.weight(.semibold))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(value)
                .font(.system(size: 28, weight: .bold).monospacedDigit())
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(accessibilityIdentifier)
    }

    /// Live text input area (mirrors highlighted text and supports direct typing/pasting).
    private var liveInputCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Analyzed Text")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if !viewModel.sourceText.isEmpty {
                    Button("Clear") {
                        viewModel.clearText()
                    }
                    .buttonStyle(.borderless)
                    .controlSize(.small)
                    .accessibilityLabel("Clear analyzed text")
                }
            }

            TextEditor(text: $viewModel.sourceText)
                .font(.body)
                .frame(minHeight: 88, maxHeight: 150)
                .padding(8)
                .background(.background, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(.separator, lineWidth: 0.75)
                )
                .accessibilityLabel("Text to analyze")
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.separator, lineWidth: 0.75)
        )
    }

    /// Alphabetically sorted, relevance-filtered numbered lists.
    @ViewBuilder
    private var dynamicReportSections: some View {
        if viewModel.report.sections.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("No Linguistic Features Detected Yet")
                    .font(.headline)
                Text("Highlight text in another app, copy text (with Clipboard Watch enabled), or type above to view live counts and relevant alphabetically sorted linguistic categories.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(.separator, lineWidth: 0.75)
            )
        } else {
            ForEach(viewModel.report.sections) { section in
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(section.category.displayTitle)
                            .font(.headline)
                        Spacer()
                        Text(section.source.badgeLabel)
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(.secondary.opacity(0.15), in: Capsule())
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(section.items.enumerated()), id: \.element.id) { index, item in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("\(index + 1).")
                                    .font(.body.monospacedDigit().weight(.medium))
                                    .foregroundStyle(.secondary)
                                    .frame(minWidth: 24, alignment: .trailing)

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(item.label)
                                            .font(.body.weight(.medium))
                                        Text(item.value)
                                            .font(.body.monospacedDigit())
                                            .foregroundStyle(.primary)
                                    }
                                    if let detail = item.detail, !detail.isEmpty {
                                        Text(detail)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(.separator, lineWidth: 0.75)
                )
            }
        }
    }
}
#endif
