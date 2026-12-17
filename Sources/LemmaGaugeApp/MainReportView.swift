#if os(macOS)
import AppKit
import LemmaGaugeCore
import SwiftUI

struct MainReportView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable var viewModel: LemmaGaugeViewModel
    let captureCoordinator: SelectionCaptureCoordinator
    let geminiSettings: GeminiSettingsController
    @State private var copiedConfirmation = false
    @FocusState private var isReportSearchFocused: Bool

    private var palette: MonochromePalette {
        MonochromePalette(colorScheme: colorScheme)
    }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Rectangle()
                .fill(palette.outline)
                .frame(height: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    captureStatusBanner
                    truncationBanner
                    fixedTopMetricsCard
                    reportSearchFilterBar
                    dynamicReportSections
                }
                .padding(20)
            }
        }
        .background(palette.surface)
        .foregroundStyle(palette.ink)
        .tint(palette.ink)
        .frame(minWidth: 520, minHeight: 480)
        // Status changes are visual only unless announced (WCAG 4.1.3 Status Messages).
        .onChange(of: viewModel.captureStatusMessage ?? viewModel.aiStatusMessage) { _, newMessage in
            announce(newMessage)
        }
        .onChange(of: viewModel.truncationNotice) { _, newNotice in
            announce(newNotice)
        }
        .onChange(of: copiedConfirmation) { _, isCopied in
            if isCopied { announce("Report copied to clipboard") }
        }
        .onReceive(NotificationCenter.default.publisher(for: .lemmaGaugeFocusReportSearch)) { _ in
            isReportSearchFocused = true
        }
    }

    private func announce(_ message: String?) {
        guard let message, !message.isEmpty else { return }
        AccessibilityNotification.Announcement(message).post()
    }

    private var headerBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("LemmaGauge")
                    .font(.headline)
                    .foregroundStyle(palette.ink)
                HStack(spacing: 6) {
                    Text("Source: \(viewModel.activeCaptureChannel.rawValue)")
                        .font(.caption)
                        .foregroundStyle(palette.secondaryInk)
                    if viewModel.isAnalyzingWithAI {
                        ProgressView()
                            .controlSize(.mini)
                        Text("Analyzing with Gemini…")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(palette.ink)
                    } else {
                        Text("· AI: \(geminiSettings.readinessSummary)")
                            .font(.caption.weight(geminiSettings.isAIAnalysisEnabled ? .semibold : .regular))
                            .foregroundStyle(geminiSettings.isAIAnalysisEnabled ? palette.ink : palette.secondaryInk)
                    }
                    if let statusMessage = viewModel.captureStatusMessage ?? viewModel.aiStatusMessage {
                        Label(statusMessage, systemImage: "exclamationmark.circle")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(palette.ink)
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
            .buttonStyle(MonochromeOutlinedButtonStyle())
            .accessibilityLabel(viewModel.isLiveCapturePaused ? "Resume live text capture" : "Pause live text capture")

            Button {
                let pasteboard = NSPasteboard.general
                pasteboard.clearContents()
                pasteboard.setString(viewModel.report.formattedNumberedReport(), forType: .string)
                pasteboard.setData(Data(), forType: SelectionCaptureCoordinator.ownCopyPasteboardType)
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
            .buttonStyle(MonochromeOutlinedButtonStyle())
            .accessibilityLabel("Copy numbered statistical report")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(palette.surface)
    }

    @ViewBuilder
    private var captureStatusBanner: some View {
        #if !MAC_APP_STORE
        if captureCoordinator.enableAccessibilityTracking && !captureCoordinator.isAccessibilityTrusted {
            HStack(spacing: 12) {
                Image(systemName: "hand.raised.fill")
                    .foregroundStyle(palette.ink)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Enable Live Highlight Tracking Across Apps")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.ink)
                    Text("Grant macOS Accessibility access so highlighting text in any app updates both menu bar widgets automatically, or use Opt-In Clipboard Watch in Settings.")
                        .font(.caption)
                        .foregroundStyle(palette.secondaryInk)
                }
                Spacer()
                Button("Grant Access…") {
                    captureCoordinator.requestAccessibilityPermission()
                }
                .buttonStyle(MonochromePrimaryButtonStyle())
            }
            .padding(12)
            .monochromeCard(cornerRadius: 10, emphasized: true)
        }
        #endif
    }

    /// Shown whenever a displayed figure or AI section covers only part of an oversized selection.
    @ViewBuilder
    private var truncationBanner: some View {
        if let notice = viewModel.truncationNotice {
            Label(notice, systemImage: "scissors")
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .monochromeCard(cornerRadius: 10, emphasized: true)
        }
    }

    /// Guidance that only names capture methods this distribution channel actually offers.
    private var emptyStateGuidance: String {
        #if MAC_APP_STORE
        return "Select text in any app and choose Services → Analyze with LemmaGauge, or turn on Clipboard Watch in Settings and copy text, to view live counts and relevant alphabetically sorted linguistic categories."
        #else
        return "Highlight text in any app, use Services → Analyze with LemmaGauge, or copy text (with Clipboard Watch enabled) to view live counts and relevant alphabetically sorted linguistic categories."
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
            Rectangle()
                .fill(palette.outline)
                .frame(height: 1)
            metricRow(
                title: "Character Count",
                value: "\(viewModel.report.displayedCharacterCount)",
                subtitle: viewModel.characterCountMode == .includingWhitespace
                    ? "Fixed Row 2 · Including Spaces"
                    : "Fixed Row 2 · Excluding Spaces",
                accessibilityIdentifier: "fixed-row-character-count"
            )
        }
        .monochromeCard(cornerRadius: 12, emphasized: true)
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
                    .foregroundStyle(palette.ink)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(palette.secondaryInk)
            }
            Spacer()
            Text(value)
                .font(.system(size: 28, weight: .bold).monospacedDigit())
                .foregroundStyle(palette.ink)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(accessibilityIdentifier)
    }

    /// Live search/operator filter bar (works with `Help -> Insert Search Operator`).
    private var reportSearchFilterBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "line.3.horizontal.decrease.circle")
                .foregroundStyle(palette.ink)
            TextField(
                "Filter report (e.g., category:tropes, source:local, source:ai, word:verb)…",
                text: $viewModel.reportSearchQuery
            )
            .textFieldStyle(.plain)
            .foregroundStyle(palette.ink)
            .focused($isReportSearchFocused)
            .accessibilityLabel("Filter report with search operators")

            if !viewModel.reportSearchQuery.isEmpty {
                Button("Clear") {
                    viewModel.clearSearchQuery()
                }
                .buttonStyle(MonochromeOutlinedButtonStyle())
                .accessibilityLabel("Clear report filter")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .monochromeInputOutline(cornerRadius: 10)
    }

    /// Alphabetically sorted, relevance-filtered numbered lists.
    @ViewBuilder
    private var dynamicReportSections: some View {
        if viewModel.report.sections.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("No Linguistic Features Detected Yet")
                    .font(.headline)
                    .foregroundStyle(palette.ink)
                Text(emptyStateGuidance)
                    .font(.subheadline)
                    .foregroundStyle(palette.secondaryInk)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .monochromeCard(cornerRadius: 12)
        } else if viewModel.filteredSections.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("No Sections Match Current Filter")
                    .font(.headline)
                    .foregroundStyle(palette.ink)
                Text("Clear the search filter above or adjust operators (e.g., category:, source:local, source:ai, word:).")
                    .font(.subheadline)
                    .foregroundStyle(palette.secondaryInk)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .monochromeCard(cornerRadius: 12)
        } else {
            ForEach(viewModel.filteredSections) { section in
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(section.category.displayTitle)
                            .font(.headline)
                            .foregroundStyle(palette.ink)
                        Spacer()
                        Text(section.source.badgeLabel)
                            .font(.caption2.weight(.semibold))
                            .monochromeBadge(filled: section.source == .geminiAI)
                    }

                    Rectangle()
                        .fill(palette.outline)
                        .frame(height: 1)

                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(section.items.enumerated()), id: \.element.id) { index, item in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("\(index + 1).")
                                    .font(.body.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(palette.secondaryInk)
                                    .frame(minWidth: 24, alignment: .trailing)

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(item.label)
                                            .font(.body.weight(.semibold))
                                            .foregroundStyle(palette.ink)
                                        Text(item.value)
                                            .font(.body.monospacedDigit())
                                            .foregroundStyle(palette.ink)
                                    }
                                    if let detail = item.detail, !detail.isEmpty {
                                        Text(detail)
                                            .font(.caption)
                                            .foregroundStyle(palette.secondaryInk)
                                    }
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .monochromeCard(cornerRadius: 12)
            }
        }
    }
}
#endif
