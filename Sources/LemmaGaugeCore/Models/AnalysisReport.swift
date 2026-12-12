import Foundation

/// Controls how the fixed Character Count row calculates characters.
public enum CharacterCountMode: String, Codable, Sendable, CaseIterable, Equatable {
    case includingWhitespace
    case excludingWhitespace
}

/// Identifies whether a report section was computed offline on-device or via AI.
/// Supports EU AI Act Art. 50 clear AI attribution in the UI.
public enum AnalysisSource: String, Codable, Sendable, Equatable {
    case localOffline
    case geminiAI
    case hybrid

    public var badgeLabel: String {
        switch self {
        case .localOffline:
            return "On-Device"
        case .geminiAI:
            return "AI-Assisted (Gemini)"
        case .hybrid:
            return "On-Device + AI-Assisted (Gemini)"
        }
    }
}

/// The 11 dynamic linguistic and rhetorical categories displayed below the two fixed top rows.
/// Always sorted alphabetically by `displayTitle`.
public enum ReportCategory: String, Codable, Sendable, CaseIterable, Equatable, Hashable, Comparable {
    case dictionRegisterAndTone
    case discourseType
    case emphasisAndNuance
    case figuresOfSpeechSchemes
    case figuresOfSpeechTropes
    case functionalRoles
    case macroOrganization
    case mechanicsOfWritingVsSpeech
    case persuasiveAppeals
    case structuralHierarchy
    case theNinePartsOfSpeech

    public var displayTitle: String {
        switch self {
        case .dictionRegisterAndTone:
            return "Diction, Register, and Tone"
        case .discourseType:
            return "Discourse Type"
        case .emphasisAndNuance:
            return "Emphasis & Nuance"
        case .figuresOfSpeechSchemes:
            return "Figures of Speech — Schemes (Patterns of Structure and Sound)"
        case .figuresOfSpeechTropes:
            return "Figures of Speech — Tropes (Shifts in Meaning)"
        case .functionalRoles:
            return "Functional Roles in a Sentence"
        case .macroOrganization:
            return "Macro-Organization"
        case .mechanicsOfWritingVsSpeech:
            return "Mechanics of Writing vs. Speech"
        case .persuasiveAppeals:
            return "Persuasive Appeals Types"
        case .structuralHierarchy:
            return "Structural Hierarchy (Smallest to Largest)"
        case .theNinePartsOfSpeech:
            return "The Nine Parts of Speech"
        }
    }

    public static func < (lhs: ReportCategory, rhs: ReportCategory) -> Bool {
        lhs.displayTitle.localizedCaseInsensitiveCompare(rhs.displayTitle) == .orderedAscending
    }
}

/// A single numbered item inside a categorized report section.
public struct ReportItem: Codable, Sendable, Equatable, Identifiable {
    public let id: String
    public let label: String
    public let value: String
    public let detail: String?
    public let isSpeechCue: Bool

    public init(
        id: String? = nil,
        label: String,
        value: String,
        detail: String? = nil,
        isSpeechCue: Bool = false
    ) {
        self.id = id ?? "\(label.lowercased().replacingOccurrences(of: " ", with: "-"))-\(value)"
        self.label = label
        self.value = value
        self.detail = detail
        self.isSpeechCue = isSpeechCue
    }
}

/// A categorized section of the main window statistical report.
public struct ReportSection: Codable, Sendable, Equatable, Identifiable {
    public var id: ReportCategory { category }
    public let category: ReportCategory
    public let source: AnalysisSource
    public let items: [ReportItem]

    public init(category: ReportCategory, source: AnalysisSource, items: [ReportItem]) {
        self.category = category
        self.source = source
        self.items = items
    }
}

/// Complete live statistical report rendered in LemmaGauge's single main window.
/// Row 1 (Word Count) and Row 2 (Character Count) are fixed; all remaining sections
/// are strictly filtered for relevance and sorted alphabetically.
public struct AnalysisReport: Codable, Sendable, Equatable {
    public let wordCount: Int
    public let characterCountIncludingSpaces: Int
    public let characterCountExcludingSpaces: Int
    public let characterCountMode: CharacterCountMode
    public let sections: [ReportSection]

    /// Fixed Top Row 2 value honoring the active character count preference.
    public var displayedCharacterCount: Int {
        switch characterCountMode {
        case .includingWhitespace:
            return characterCountIncludingSpaces
        case .excludingWhitespace:
            return characterCountExcludingSpaces
        }
    }

    public init(
        wordCount: Int,
        characterCountIncludingSpaces: Int,
        characterCountExcludingSpaces: Int,
        characterCountMode: CharacterCountMode = .includingWhitespace,
        sections: [ReportSection],
        includeSpeechCues: Bool = false
    ) {
        self.wordCount = max(0, wordCount)
        self.characterCountIncludingSpaces = max(0, characterCountIncludingSpaces)
        self.characterCountExcludingSpaces = max(0, characterCountExcludingSpaces)
        self.characterCountMode = characterCountMode

        // Enforce relevance filtering (omit empty sections & non-observable speech cues on plain prose)
        // and strict alphabetical ordering by category display title.
        self.sections = sections
            .compactMap { section -> ReportSection? in
                let filteredItems = includeSpeechCues
                    ? section.items
                    : section.items.filter { !$0.isSpeechCue }
                guard !filteredItems.isEmpty else { return nil }
                return ReportSection(
                    category: section.category,
                    source: section.source,
                    items: filteredItems
                )
            }
            .sorted { $0.category < $1.category }
    }

    /// Renders a plain-text numbered-list representation for accessibility, copy-report, and tests.
    public func formattedNumberedReport() -> String {
        var lines: [String] = [
            "Word Count: \(wordCount)",
            "Character Count: \(displayedCharacterCount)",
        ]

        for section in sections {
            lines.append("")
            lines.append("\(section.category.displayTitle) [\(section.source.badgeLabel)]")
            for (index, item) in section.items.enumerated() {
                if let detail = item.detail, !detail.isEmpty {
                    lines.append("\(index + 1). \(item.label): \(item.value) (\(detail))")
                } else {
                    lines.append("\(index + 1). \(item.label): \(item.value)")
                }
            }
        }

        return lines.joined(separator: "\n")
    }
}
