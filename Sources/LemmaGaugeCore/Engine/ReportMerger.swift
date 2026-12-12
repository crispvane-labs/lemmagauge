import Foundation

/// Structured linguistic & rhetorical result returned by GeminiFreeClient.
public struct GeminiAnalysisResult: Sendable, Equatable {
    public let isSpeechOrDialogueText: Bool
    public let sections: [ReportSection]

    public init(isSpeechOrDialogueText: Bool, sections: [ReportSection]) {
        self.isSpeechOrDialogueText = isSpeechOrDialogueText
        self.sections = sections
    }
}

/// Pure deterministic merger combining instant offline local metrics with optional BYOK Gemini AI sections.
public enum ReportMerger {
    /// Merges `local` and `aiResult`:
    /// - Preserves exact local Word Count (Fixed Row 1) and Character Count (Fixed Row 2).
    /// - Keeps local `theNinePartsOfSpeech` counts authoritative (never overwritten by AI estimates).
    /// - Combines overlapping categories (e.g., `mechanicsOfWritingVsSpeech`) as `.hybrid` without duplicates.
    /// - Applies speech-cue auto-omission (`includeSpeechCues: aiResult.isSpeechOrDialogueText`).
    /// - Sorts all resulting relevant sections strictly alphabetically.
    public static func merge(
        local: AnalysisReport,
        aiResult: GeminiAnalysisResult
    ) -> AnalysisReport {
        var sectionMap: [ReportCategory: ReportSection] = [:]
        for section in local.sections {
            sectionMap[section.category] = section
        }

        for aiSection in aiResult.sections {
            // Keep instant local NLTagger counts authoritative for The Nine Parts of Speech.
            if aiSection.category == .theNinePartsOfSpeech, sectionMap[.theNinePartsOfSpeech] != nil {
                continue
            }

            if let existing = sectionMap[aiSection.category] {
                var mergedItems = existing.items
                let existingLabels = Set(existing.items.map { $0.label.lowercased() })
                for item in aiSection.items where !existingLabels.contains(item.label.lowercased()) {
                    mergedItems.append(item)
                }
                sectionMap[aiSection.category] = ReportSection(
                    category: aiSection.category,
                    source: .hybrid,
                    items: mergedItems
                )
            } else {
                sectionMap[aiSection.category] = aiSection
            }
        }

        return AnalysisReport(
            wordCount: local.wordCount,
            characterCountIncludingSpaces: local.characterCountIncludingSpaces,
            characterCountExcludingSpaces: local.characterCountExcludingSpaces,
            characterCountMode: local.characterCountMode,
            sections: Array(sectionMap.values),
            includeSpeechCues: aiResult.isSpeechOrDialogueText
        )
    }
}
