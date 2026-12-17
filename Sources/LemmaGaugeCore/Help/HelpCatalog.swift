import Foundation

/// The top-level Help menu items displayed below the fixed top Search Help item,
/// sorted strictly alphabetically by `title`. (`About` lives under the App Name menu
/// while remaining searchable in `HelpCatalog`.)
public enum HelpMenuItem: String, CaseIterable, Sendable, Equatable, Comparable {
    case about
    case featuresAndUsageGuide
    case insertSearchOperator
    case legalAndLicenses
    case privacyAndSecurity
    case reportAConcern
    case searchOperatorAndCommandReference
    case shortcutKeys
    case thirdPartyNoticesAndConsent

    /// Items rendered directly in the `Help` menu bar dropdown (excludes `About`, which lives in the App Name menu).
    public static var helpMenuDropdownCases: [HelpMenuItem] {
        allCases.filter { $0 != .about }.sorted()
    }

    public var title: String {
        switch self {
        case .about:
            return "About"
        case .featuresAndUsageGuide:
            return "Features and Usage guide"
        case .insertSearchOperator:
            return "Insert Search Operator"
        case .legalAndLicenses:
            return "Legal & Licenses"
        case .privacyAndSecurity:
            return "Privacy & Security"
        case .reportAConcern:
            return "Report a Concern"
        case .searchOperatorAndCommandReference:
            return "Search Operator & Command Reference"
        case .shortcutKeys:
            return "Shortcut Keys"
        case .thirdPartyNoticesAndConsent:
            return "Third Party Notices & Consent"
        }
    }

    public static func < (lhs: HelpMenuItem, rhs: HelpMenuItem) -> Bool {
        lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
    }
}

/// Supported live report search operators inserted via `Help -> Insert Search Operator`.
public enum ReportSearchOperator: String, CaseIterable, Sendable, Identifiable, Equatable {
    case category = "category:"
    case sourceLocal = "source:local"
    case sourceAI = "source:ai"
    case speechOnly = "speech:only"
    case word = "word:"

    public var id: String { rawValue }

    public var menuTitle: String {
        switch self {
        case .category:
            return "category: (Filter by category name)"
        case .sourceLocal:
            return "source:local (On-Device sections only)"
        case .sourceAI:
            return "source:ai (AI-Assisted Gemini sections only)"
        case .speechOnly:
            return "speech:only (Speech/dialogue cues only)"
        case .word:
            return "word: (Filter items containing a term)"
        }
    }

    public var insertionSnippet: String {
        switch self {
        case .category:
            return "category:"
        case .sourceLocal:
            return "source:local"
        case .sourceAI:
            return "source:ai"
        case .speechOnly:
            return "speech:only"
        case .word:
            return "word:"
        }
    }
}

/// Filters dynamic report sections using structured search operators while always preserving
/// Fixed Top Row 1 (Word Count) and Fixed Top Row 2 (Character Count).
public struct ReportSearchFilter: Sendable, Equatable {
    public let rawQuery: String
    public let categoryFilter: String?
    public let sourceFilter: AnalysisSource?
    public let speechOnly: Bool
    public let freeTextTerms: [String]

    public init(query: String) {
        self.rawQuery = query
        var cat: String?
        var src: AnalysisSource?
        var speech = false
        var terms: [String] = []

        let tokens = query
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)

        for token in tokens {
            let lower = token.lowercased()
            if lower.hasPrefix("category:") {
                let value = String(lower.dropFirst("category:".count))
                if !value.isEmpty { cat = value }
            } else if lower == "source:local" || lower == "source:offline" {
                src = .localOffline
            } else if lower == "source:ai" || lower == "source:gemini" {
                src = .geminiAI
            } else if lower == "source:hybrid" {
                src = .hybrid
            } else if lower == "speech:only" {
                speech = true
            } else if lower.hasPrefix("word:") {
                let value = String(lower.dropFirst("word:".count))
                if !value.isEmpty { terms.append(value) }
            } else if !lower.isEmpty {
                terms.append(lower)
            }
        }

        self.categoryFilter = cat
        self.sourceFilter = src
        self.speechOnly = speech
        self.freeTextTerms = terms
    }

    public var isEmpty: Bool {
        categoryFilter == nil && sourceFilter == nil && !speechOnly && freeTextTerms.isEmpty
    }

    public func apply(to sections: [ReportSection]) -> [ReportSection] {
        guard !isEmpty else { return sections }

        return sections.compactMap { section -> ReportSection? in
            if let categoryFilter {
                let titleMatch = section.category.displayTitle.lowercased().contains(categoryFilter)
                let rawMatch = section.category.rawValue.lowercased().contains(categoryFilter)
                if !titleMatch && !rawMatch {
                    return nil
                }
            }

            if let sourceFilter {
                switch sourceFilter {
                case .localOffline:
                    if section.source != .localOffline && section.source != .hybrid { return nil }
                case .geminiAI:
                    if section.source != .geminiAI && section.source != .hybrid { return nil }
                case .hybrid:
                    if section.source != .hybrid { return nil }
                }
            }

            let matchingItems = section.items.filter { item in
                if speechOnly && !item.isSpeechCue {
                    return false
                }
                if freeTextTerms.isEmpty {
                    return true
                }
                let haystack = [
                    section.category.displayTitle,
                    item.label,
                    item.value,
                    item.detail ?? "",
                ].joined(separator: " ").lowercased()
                return freeTextTerms.allSatisfy { haystack.contains($0) }
            }

            guard !matchingItems.isEmpty else { return nil }
            return ReportSection(category: section.category, source: section.source, items: matchingItems)
        }
    }
}

/// Structured Help article rendered inside LemmaGauge's searchable Help Viewer window.
public struct HelpTopic: Identifiable, Sendable, Equatable {
    public let id: String
    public let group: HelpMenuItem
    public let title: String
    public let summary: String
    public let body: String
    public let keywords: [String]

    public init(
        id: String,
        group: HelpMenuItem,
        title: String,
        summary: String,
        body: String,
        keywords: [String]
    ) {
        self.id = id
        self.group = group
        self.title = title
        self.summary = summary
        self.body = body
        self.keywords = keywords
    }
}

/// Central zero-PII Help catalog supporting real-time search and direct topic navigation.
public enum HelpCatalog {
    public static let allTopics: [HelpTopic] = [
        HelpTopic(
            id: "about-lemmagauge",
            group: .about,
            title: "About LemmaGauge",
            summary: "Version 0.1.0 · Native macOS Apple Silicon writer's assistive utility.",
            body: """
            LemmaGauge (v0.1.0) is a local-first, zero-PII macOS writer's assistive app built by LemmaGauge Contributors.

            • Two independent macOS menu bar widgets display live Word Count (W) and Character Count (C).
            • A single main window renders Fixed Row 1 (Word Count), Fixed Row 2 (Character Count), and alphabetically sorted numbered lists for only the linguistic and rhetorical features relevant to your highlighted text.
            • Core word, character, punctuation/grapheme, and Nine Parts of Speech metrics run 100% offline via Apple's NaturalLanguage framework.
            • LemmaGauge operates locally with zero developer telemetry or analytics. Deep AI linguistic analysis is strictly optional, advisory-only, and labeled on-screen.
            """,
            keywords: ["about", "version", "contributors", "arm64", "overview"]
        ),
        HelpTopic(
            id: "features-quickstart",
            group: .featuresAndUsageGuide,
            title: "Quick Start & Menu Bar Widgets",
            summary: "How the two menu bar widgets (W and C) and single report window work together.",
            body: """
            1. Look in the top macOS menu bar for two independent live counters: Word Count (W) and Character Count (C).
            2. Click either menu bar widget to view quick stats, toggle either widget independently, or click Open Report Window.
            3. Close the main window anytime with ⌘W; reopen it via the Dock icon, Window → Show LemmaGauge Report (⌘0), or either menu bar widget.
            4. Press ⇧⌘C (or click Copy Report) to copy the formatted numbered report to your clipboard.
            """,
            keywords: ["quick start", "menu bar", "widgets", "word count", "character count", "window"]
        ),
        HelpTopic(
            id: "features-capture-modes",
            group: .featuresAndUsageGuide,
            title: "Live Highlighting & Sandbox Modes",
            summary: "Direct Notarized Accessibility live capture vs. Mac App Store Sandbox fallback.",
            body: """
            • Direct Channel: Grant Accessibility permission in Settings (⌘,) so highlighting text in Notes, Pages, Safari, or editors updates both menu bar widgets automatically.
            • Mac App Store Sandbox Channel: Uses macOS Services (Analyze with LemmaGauge) and Opt-In Clipboard Watch with App Sandbox strictly enabled.
            • Use Pause Sync in the main window header anytime to freeze live highlight and clipboard updates while keeping current metrics visible. Text copied or highlighted while paused is not picked up when you resume. The Services command still works while paused because you invoke it explicitly.
            """,
            keywords: ["accessibility", "highlight", "clipboard", "services", "sandbox", "pause"]
        ),
        HelpTopic(
            id: "features-11-categories",
            group: .featuresAndUsageGuide,
            title: "Alphabetical 11-Category Report Guide",
            summary: "Fixed top 2 rows plus 11 relevance-filtered English linguistic and rhetorical categories.",
            body: """
            Fixed Top Rows:
            • Row 1 (Fixed): Word Count
            • Row 2 (Fixed): Character Count (including or excluding spaces)

            Dynamic Alphabetical Categories (displayed only when relevant to the highlighted text):
            1. Diction, Register, and Tone
            2. Discourse Type
            3. Emphasis & Nuance
            4. Figures of Speech — Schemes (Patterns of Structure and Sound)
            5. Figures of Speech — Tropes (Shifts in Meaning)
            6. Functional Roles in a Sentence
            7. Macro-Organization
            8. Mechanics of Writing vs. Speech
            9. Persuasive Appeals Types
            10. Structural Hierarchy (Smallest to Largest)
            11. The Nine Parts of Speech
            """,
            keywords: ["categories", "alphabetical", "parts of speech", "tropes", "schemes", "hierarchy"]
        ),
        HelpTopic(
            id: "features-gemini-setup",
            group: .featuresAndUsageGuide,
            title: "BYOK Gemini Free API Setup",
            summary: "Configure your own free Gemini API key in macOS Keychain with explicit opt-in consent.",
            body: """
            1. Open Settings (Settings → Open Settings) and scroll to Gemini Free AI Analysis (Bring Your Own Key).
            2. Paste your personal Gemini Free API key and click Save to Keychain. Your key is stored exclusively in macOS Keychain (never in UserDefaults or logs).
            3. Click Review & Enable Consent… to review the Apple Guideline 5.1.2(i) disclosure and explicitly opt in.
            4. LemmaGauge debounces AI requests by 700 ms and caches the last 20 selections in memory to respect free-tier rate limits.
            """,
            keywords: ["gemini", "api key", "keychain", "free tier", "settings", "debounce"]
        ),
        HelpTopic(
            id: "search-operator-reference",
            group: .searchOperatorAndCommandReference,
            title: "Search Operator & Command Reference",
            summary: "All live report filter operators for narrowing statistical analysis categories.",
            body: """
            Report Search Operators (type in the main window search bar or use Help → Insert Search Operator):
            • category:<name>  — Filter to categories matching <name> (e.g., category:tropes, category:speech)
            • source:local     — Show only On-Device offline sections (and hybrid sections)
            • source:ai        — Show only AI-Assisted (Gemini) sections (and hybrid sections)
            • speech:only      — Show only speech/dialogue cue items when present
            • word:<term>      — Filter items whose label, value, or evidence contains <term>

            Keyboard Shortcuts:
            All app shortcut keys start unassigned by default on a fresh install. Open Help → Shortcut Keys to view the alphabetical list of all app elements and their current assignments, or open Settings → Shortcut Keys to assign custom shortcuts.
            """,
            keywords: ["operator", "search", "command", "shortcut", "category:", "source:local", "source:ai", "word:"]
        ),
        HelpTopic(
            id: "shortcut-keys-guide",
            group: .shortcutKeys,
            title: "Shortcut Keys",
            summary: "Alphabetical guide to all app elements and their currently assigned keyboard shortcuts.",
            body: """
            By default on a fresh installation or first startup, no keyboard shortcuts are assigned to any LemmaGauge element or function.

            You can assign, change, clear, or reset shortcut keys for every element of the app at any time in Settings → Shortcut Keys. The alphabetical table below updates live whenever you change your shortcuts.
            """,
            keywords: ["shortcut", "shortcuts", "hotkey", "hotkeys", "keybinding", "keyboard", "keys", "unassigned", "settings"]
        ),
        HelpTopic(
            id: "legal-mit-license",
            group: .legalAndLicenses,
            title: "MIT Software License",
            summary: "Open-source MIT license governing LemmaGauge source code.",
            body: """
            MIT License — Copyright (c) 2026 LemmaGauge Contributors.

            Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files, to deal in the Software without restriction, subject to retaining the copyright and permission notice. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
            """,
            keywords: ["mit", "license", "legal", "copyright"]
        ),
        HelpTopic(
            id: "legal-trademark-notice",
            group: .legalAndLicenses,
            title: "Trademark & Brand Notice",
            summary: "Separation of source code license from LemmaGauge brand assets and non-affiliation.",
            body: """
            Any open-source license granted for source code grants NO rights to use the LemmaGauge name, logos, app icons, screenshots, or store listing copy to redistribute modified builds.

            LemmaGauge is an independent project and is not affiliated with, sponsored by, or endorsed by Apple Inc., Alphabet Inc., Google LLC, Microsoft Corporation, or GitHub, Inc.
            """,
            keywords: ["trademark", "brand", "non-affiliation", "apple", "google"]
        ),
        HelpTopic(
            id: "legal-acl-rights",
            group: .legalAndLicenses,
            title: "Australian Consumer Law & Statutory Rights",
            summary: "Non-excludable consumer guarantees and AU Privacy Act APP 1.7–1.9 alignment.",
            body: """
            Nothing in LemmaGauge's license or privacy policy excludes, restricts, or modifies any non-excludable consumer guarantee or statutory right under the Australian Consumer Law (ACL) or applicable international consumer protection laws.

            Under Australian Privacy Act APP 1.7–1.9, LemmaGauge does not use personal information in automated decision-making affecting legal or similarly significant rights.
            """,
            keywords: ["acl", "australian", "statutory", "app 1.8", "adm", "consumer"]
        ),
        HelpTopic(
            id: "privacy-zero-pii",
            group: .privacyAndSecurity,
            title: "Zero-PII Local-First Architecture",
            summary: "No user accounts, no developer backend servers, no analytics or telemetry.",
            body: """
            LemmaGauge collects zero Personal Identifying Information (PII), zero usage telemetry, and zero advertising identifiers. All preferences remain on your Mac, and optional Gemini API keys are stored solely in macOS Keychain (kSecAttrAccessibleWhenUnlockedThisDeviceOnly).
            """,
            keywords: ["privacy", "zero-pii", "local", "telemetry", "keychain"]
        ),
        HelpTopic(
            id: "privacy-sensitive-filter",
            group: .privacyAndSecurity,
            title: "Sensitive App & Password Protection",
            summary: "Automatic capture blocking for password managers, Terminal, and Secure Input.",
            body: """
            LemmaGauge automatically pauses capture and refuses to read text when:
            • macOS Secure Event Input is active
            • The focused field has role AXSecureTextField or AXPasswordField
            • A password manager or terminal is frontmost (Passwords, Keychain Access, 1Password, Bitwarden, Dashlane, KeePassXC, Terminal, iTerm2)
            • A clipboard item carries concealed/transient password-manager pasteboard markers.
            """,
            keywords: ["password", "secure input", "1password", "bitwarden", "terminal", "security"]
        ),
        HelpTopic(
            id: "privacy-eu-cra",
            group: .privacyAndSecurity,
            title: "EU CRA Vulnerability Disclosure",
            summary: "Coordinated private security disclosure with 24h/72h response timelines.",
            body: """
            Please do not disclose security vulnerabilities in public issues or store reviews. Report vulnerabilities privately via GitHub Private Vulnerability Reporting in crispvane-labs/lemmagauge.

            Target timelines: 24-hour acknowledgement for actively exploited/critical vulnerabilities (supporting EU Cyber Resilience Act Art. 14) and 72 hours for standard reports.
            """,
            keywords: ["security", "cra", "vulnerability", "disclosure", "24h", "72h"]
        ),
        HelpTopic(
            id: "third-party-notices",
            group: .thirdPartyNoticesAndConsent,
            title: "Third-Party Notices & SBOM",
            summary: "Zero external Swift packages; Apple system frameworks and optional Gemini REST API.",
            body: """
            LemmaGauge has zero third-party Swift Package Manager dependencies (verified in sbom.cdx.json, CycloneDX 1.5). It links strictly to Apple macOS system frameworks (Foundation, NaturalLanguage, Security, CryptoKit, SwiftUI, AppKit, ApplicationServices, Carbon, Observation).

            Optional Gemini AI requests travel directly from your device to Google's Generative Language API using your own API key.
            """,
            keywords: ["third party", "sbom", "cyclonedx", "dependencies", "frameworks"]
        ),
        HelpTopic(
            id: "third-party-ai-consent",
            group: .thirdPartyNoticesAndConsent,
            title: "Apple Guideline 5.1.2(i) AI Consent Disclosure",
            summary: "Explicit opt-in required before any highlighted text leaves your Mac.",
            body: AIConsentState.disclosureBullets
                .enumerated()
                .map { "\($0.offset + 1). \($0.element)" }
                .joined(separator: "\n\n"),
            keywords: ["consent", "5.1.2", "gemini", "opt-in", "eu ai act"]
        ),
    ]

    public static func topic(id: String) -> HelpTopic? {
        allTopics.first { $0.id == id }
    }

    public static func search(_ query: String) -> [HelpTopic] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return allTopics }
        let terms = trimmed.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        return allTopics.filter { topic in
            let haystack = ([topic.title, topic.summary, topic.body, topic.group.title] + topic.keywords)
                .joined(separator: " ")
                .lowercased()
            return terms.allSatisfy { haystack.contains($0) }
        }
    }
}

/// Sorts top-level macOS menu bar items on the same row as `Help` strictly alphabetically
/// while preserving index 0 (the macOS application name menu, e.g., `LemmaGauge`).
public enum MenuBarTopLevelSorter {
    public static func sortedTopLevelMenuTitles(_ titles: [String]) -> [String] {
        guard titles.count > 2 else { return titles }
        let appMenu = titles[0]
        let sortedPeerMenus = titles.dropFirst().sorted {
            $0.localizedCaseInsensitiveCompare($1) == .orderedAscending
        }
        return [appMenu] + sortedPeerMenus
    }

    /// Zero-allocation fast-path check indicating whether all peer top-level menus after index 0
    /// are already strictly ordered in localized case-insensitive ascending order.
    public static func isAlreadySorted(_ titles: [String]) -> Bool {
        guard titles.count > 2 else { return true }
        for index in 1..<(titles.count - 1) {
            if titles[index].localizedCaseInsensitiveCompare(titles[index + 1]) == .orderedDescending {
                return false
            }
        }
        return true
    }
}

/// Builds a strictly zero-PII diagnostic summary for `Help -> Report a Concern -> Copy Diagnostic Summary`.
/// Never includes highlighted text, API keys, usernames, or local filesystem paths.
public enum ZeroPIIDiagnosticBuilder {
    public static func build(
        appVersion: String = "0.1.0",
        channel: String,
        aiReadiness: String,
        isLiveCapturePaused: Bool,
        osVersion: String = ProcessInfo.processInfo.operatingSystemVersionString
    ) -> String {
        """
        LemmaGauge Diagnostic Summary (Zero-PII)
        - App Version: \(appVersion)
        - Distribution Channel: \(channel)
        - macOS Version: \(osVersion)
        - AI Mode Status: \(aiReadiness)
        - Live Capture Paused: \(isLiveCapturePaused ? "Yes" : "No")
        - User Text Included: None (excluded by design)
        """
    }
}
