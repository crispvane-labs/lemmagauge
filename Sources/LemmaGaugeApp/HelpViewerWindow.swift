#if os(macOS)
import LemmaGaugeCore
import Observation
import SwiftUI

/// Observable navigation state for LemmaGauge's searchable Help Viewer window.
@MainActor
@Observable
final class HelpViewerState {
    var searchQuery: String = ""
    var selectedTopicID: String? = "features-quickstart"
    var focusSearchFieldTrigger: Int = 0

    func openTopic(_ id: String) {
        searchQuery = ""
        selectedTopicID = id
    }

    func openSearch() {
        focusSearchFieldTrigger += 1
    }
}

/// Interactive Help Viewer window with fixed top Search Help box and strict black/white outlines.
struct HelpViewerWindow: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable var helpState: HelpViewerState
    @Bindable var shortcutStore: ShortcutPreferencesStore
    @FocusState private var isSearchFieldFocused: Bool

    private var palette: MonochromePalette {
        MonochromePalette(colorScheme: colorScheme)
    }

    private var filteredTopics: [HelpTopic] {
        HelpCatalog.search(helpState.searchQuery)
    }

    private var activeTopic: HelpTopic? {
        if let id = helpState.selectedTopicID,
           let match = filteredTopics.first(where: { $0.id == id }) {
            return match
        }
        return filteredTopics.first
    }

    var body: some View {
        VStack(spacing: 0) {
            // Fixed Top Search Help Bar
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(palette.ink)
                TextField("Search Help topics, operators, or shortcuts…", text: $helpState.searchQuery)
                    .textFieldStyle(.plain)
                    .foregroundStyle(palette.ink)
                    .focused($isSearchFieldFocused)
                    .accessibilityLabel("Search Help")
                if !helpState.searchQuery.isEmpty {
                    Button {
                        helpState.searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(palette.ink)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear Help search")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .monochromeInputOutline(cornerRadius: 8)
            .padding(12)
            .background(palette.surface)

            Rectangle()
                .fill(palette.outline)
                .frame(height: 1)

            NavigationSplitView {
                List(filteredTopics, selection: $helpState.selectedTopicID) { topic in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(topic.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.ink)
                        Text(topic.group.title)
                            .font(.caption2)
                            .foregroundStyle(palette.secondaryInk)
                    }
                    .padding(.vertical, 3)
                    .tag(topic.id)
                }
                .scrollContentBackground(.hidden)
                .background(palette.surface)
                .navigationSplitViewColumnWidth(min: 220, ideal: 260)
            } detail: {
                if let topic = activeTopic {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(topic.group.title.uppercased())
                                .font(.caption2.weight(.bold))
                                .monochromeBadge(filled: false)
                            Text(topic.title)
                                .font(.title2.weight(.bold))
                                .foregroundStyle(palette.ink)
                            Text(topic.summary)
                                .font(.subheadline)
                                .foregroundStyle(palette.secondaryInk)
                            Rectangle()
                                .fill(palette.outline)
                                .frame(height: 1)
                            Text(topic.body)
                                .font(.body)
                                .foregroundStyle(palette.ink)
                                .lineSpacing(4)
                                .textSelection(.enabled)

                            if topic.id == "shortcut-keys-guide" {
                                shortcutKeysLiveTable
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(20)
                        .monochromeCard(cornerRadius: 12)
                        .padding(16)
                    }
                    .background(palette.surface)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "questionmark.circle")
                            .font(.largeTitle)
                            .foregroundStyle(palette.ink)
                        Text("No matching Help topics")
                            .font(.headline)
                            .foregroundStyle(palette.ink)
                        Text("Try searching for \"operator\", \"Gemini\", \"sandbox\", or \"license\".")
                            .font(.subheadline)
                            .foregroundStyle(palette.secondaryInk)
                    }
                    .padding(24)
                    .monochromeCard(cornerRadius: 12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(palette.surface)
                }
            }
        }
        .background(palette.surface)
        .foregroundStyle(palette.ink)
        .tint(palette.ink)
        .frame(minWidth: 660, minHeight: 460)
        .onAppear {
            isSearchFieldFocused = true
        }
        .onChange(of: helpState.focusSearchFieldTrigger) { _, _ in
            isSearchFieldFocused = true
        }
    }

    private var shortcutKeysLiveTable: some View {
        VStack(alignment: .leading, spacing: 8) {
            Rectangle()
                .fill(palette.outline)
                .frame(height: 1)

            HStack {
                Text("All App Shortcut Keys (Alphabetical)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(palette.ink)
                Spacer()
                SettingsLink {
                    Text("Customize in Settings")
                }
                .buttonStyle(MonochromeOutlinedButtonStyle())
            }

            VStack(spacing: 6) {
                ForEach(shortcutStore.alphabeticalGuideRows()) { row in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.title)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(palette.ink)
                            Text(row.appArea)
                                .font(.caption2)
                                .foregroundStyle(palette.secondaryInk)
                        }
                        Spacer()
                        Text(row.bindingDisplay)
                            .font(.system(.caption, design: .monospaced).weight(row.isAssigned ? .semibold : .regular))
                            .monochromeBadge(filled: row.isAssigned)
                            .accessibilityLabel("\(row.title): \(row.binding?.accessibilityDescription ?? "Not assigned")")
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .monochromeCard(cornerRadius: 8)
                }
            }
        }
        .padding(.top, 4)
    }
}
#endif
