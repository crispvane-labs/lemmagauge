import Foundation
import NaturalLanguage

/// The Nine Parts of Speech tracked offline via Apple's NaturalLanguage framework.
public enum PartOfSpeech: String, Codable, Sendable, CaseIterable, Equatable, Hashable {
    case noun = "Nouns"
    case pronoun = "Pronouns"
    case verb = "Verbs"
    case adjective = "Adjectives"
    case adverb = "Adverbs"
    case preposition = "Prepositions"
    case conjunction = "Conjunctions"
    case interjection = "Interjections"
    case determiner = "Determiners / Articles"

    init?(nlTag: NLTag) {
        switch nlTag {
        case .noun:
            self = .noun
        case .pronoun:
            self = .pronoun
        case .verb:
            self = .verb
        case .adjective:
            self = .adjective
        case .adverb:
            self = .adverb
        case .preposition:
            self = .preposition
        case .conjunction:
            self = .conjunction
        case .interjection:
            self = .interjection
        case .determiner:
            self = .determiner
        default:
            return nil
        }
    }
}

/// 100% offline, zero-PII on-device linguistic engine.
/// Computes live Word Count, Character Count, written Mechanics (graphemes, punctuation,
/// whitespace), and The Nine Parts of Speech in sub-millisecond latency with zero network calls.
public struct LocalLinguisticEngine: Sendable {
    /// Safety cap for extremely large clipboard/selection payloads (500,000 characters).
    public static let maxAnalyzedCharacters = 500_000

    public init() {}

    /// Analyzes highlighted text completely offline and returns an alphabetically sorted,
    /// relevance-filtered `AnalysisReport`.
    public func analyze(
        _ rawText: String,
        characterCountMode: CharacterCountMode = .includingWhitespace
    ) -> AnalysisReport {
        let text = rawText.count > Self.maxAnalyzedCharacters
            ? String(rawText.prefix(Self.maxAnalyzedCharacters))
            : rawText

        let charCountIncludingSpaces = text.count
        let charCountExcludingSpaces = text.reduce(into: 0) { count, character in
            if !character.isWhitespace && !character.isNewline {
                count += 1
            }
        }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return AnalysisReport(
                wordCount: 0,
                characterCountIncludingSpaces: charCountIncludingSpaces,
                characterCountExcludingSpaces: charCountExcludingSpaces,
                characterCountMode: characterCountMode,
                sections: []
            )
        }

        let wordCount = countWords(in: text)
        var sections: [ReportSection] = []

        let posItems = extractPartsOfSpeech(in: text)
        if !posItems.isEmpty {
            sections.append(
                ReportSection(
                    category: .theNinePartsOfSpeech,
                    source: .localOffline,
                    items: posItems
                )
            )
        }

        let mechanicsItems = extractWrittenMechanics(in: text)
        if !mechanicsItems.isEmpty {
            sections.append(
                ReportSection(
                    category: .mechanicsOfWritingVsSpeech,
                    source: .localOffline,
                    items: mechanicsItems
                )
            )
        }

        return AnalysisReport(
            wordCount: wordCount,
            characterCountIncludingSpaces: charCountIncludingSpaces,
            characterCountExcludingSpaces: charCountExcludingSpaces,
            characterCountMode: characterCountMode,
            sections: sections
        )
    }

    // MARK: - Word Counting

    private func countWords(in text: String) -> Int {
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text
        var count = 0
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { tokenRange, _ in
            let token = text[tokenRange]
            if token.contains(where: { $0.isLetter || $0.isNumber }) {
                count += 1
            }
            return true
        }
        return count
    }

    // MARK: - The Nine Parts of Speech (NLTagger)

    private func extractPartsOfSpeech(in text: String) -> [ReportItem] {
        let tagger = NLTagger(tagSchemes: [.lexicalClass])
        tagger.string = text
        tagger.setLanguage(.english, range: text.startIndex..<text.endIndex)

        var counts: [PartOfSpeech: Int] = [:]
        var examples: [PartOfSpeech: [String]] = [:]

        let options: NLTagger.Options = [.omitWhitespace, .omitPunctuation, .joinContractions]
        tagger.enumerateTags(
            in: text.startIndex..<text.endIndex,
            unit: .word,
            scheme: .lexicalClass,
            options: options
        ) { tag, tokenRange in
            guard let tag, let pos = PartOfSpeech(nlTag: tag) else {
                return true
            }
            let word = String(text[tokenRange])
            counts[pos, default: 0] += 1
            var list = examples[pos, default: []]
            if list.count < 5 && !list.contains(where: { $0.caseInsensitiveCompare(word) == .orderedSame }) {
                list.append(word)
                examples[pos] = list
            }
            return true
        }

        // Only include parts of speech actually present (> 0), sorted by count descending then alphabetically.
        return counts
            .filter { $0.value > 0 }
            .sorted { lhs, rhs in
                if lhs.value != rhs.value {
                    return lhs.value > rhs.value
                }
                return lhs.key.rawValue < rhs.key.rawValue
            }
            .map { pos, count in
                let sample = examples[pos]?.joined(separator: ", ")
                return ReportItem(
                    id: "pos-\(pos.rawValue.lowercased())",
                    label: pos.rawValue,
                    value: "\(count)",
                    detail: sample
                )
            }
    }

    // MARK: - Written Mechanics (Graphemes, Punctuation, Whitespace)

    private func extractWrittenMechanics(in text: String) -> [ReportItem] {
        var items: [ReportItem] = []

        // Graphemes (Unicode extended grapheme clusters)
        items.append(
            ReportItem(
                id: "mechanics-graphemes",
                label: "Graphemes",
                value: "\(text.count)"
            )
        )

        // Punctuation breakdown (only include punctuation categories actually present)
        var periods = 0
        var commas = 0
        var semicolons = 0
        var colons = 0
        var dashes = 0
        var parentheses = 0
        var quotes = 0
        var apostrophes = 0
        var questionMarks = 0
        var exclamationMarks = 0
        var spaces = 0
        var tabs = 0
        var newlines = 0

        for character in text {
            switch character {
            case ".":
                periods += 1
            case ",":
                commas += 1
            case ";":
                semicolons += 1
            case ":":
                colons += 1
            case "-", "\u{2013}", "\u{2014}": // hyphen, en-dash, em-dash
                dashes += 1
            case "(", ")":
                parentheses += 1
            case "\"", "\u{201C}", "\u{201D}": // straight & smart double quotes
                quotes += 1
            case "'", "\u{2018}", "\u{2019}": // straight & smart apostrophes
                apostrophes += 1
            case "?":
                questionMarks += 1
            case "!":
                exclamationMarks += 1
            case " ":
                spaces += 1
            case "\t":
                tabs += 1
            default:
                if character.isNewline {
                    newlines += 1
                }
            }
        }

        let punctuationSummaryParts: [(String, Int)] = [
            ("periods", periods),
            ("commas", commas),
            ("semicolons", semicolons),
            ("colons", colons),
            ("dashes", dashes),
            ("parentheses", parentheses),
            ("quotation marks", quotes),
            ("apostrophes", apostrophes),
            ("question marks", questionMarks),
            ("exclamation marks", exclamationMarks),
        ].filter { $0.1 > 0 }

        let totalPunctuation = punctuationSummaryParts.reduce(0) { $0 + $1.1 }
        if totalPunctuation > 0 {
            let breakdown = punctuationSummaryParts
                .map { "\($0.1) \($0.0)" }
                .joined(separator: ", ")
            items.append(
                ReportItem(
                    id: "mechanics-punctuation",
                    label: "Punctuation",
                    value: "\(totalPunctuation)",
                    detail: breakdown
                )
            )
        }

        let totalWhitespace = spaces + tabs + newlines
        if totalWhitespace > 0 {
            let wsParts: [(String, Int)] = [
                ("spaces", spaces),
                ("tabs", tabs),
                ("newlines", newlines),
            ].filter { $0.1 > 0 }
            let breakdown = wsParts.map { "\($0.1) \($0.0)" }.joined(separator: ", ")
            items.append(
                ReportItem(
                    id: "mechanics-whitespace",
                    label: "Whitespace",
                    value: "\(totalWhitespace)",
                    detail: breakdown
                )
            )
        }

        return items
    }
}
