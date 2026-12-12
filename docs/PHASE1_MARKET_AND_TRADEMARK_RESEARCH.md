# Phase 1: Market Research & Preliminary Brand Clearance — LemmaGauge

**Baseline Date:** 13 December 2026  
**Target Platform:** macOS menu bar utility first (cross-platform expansion later)  
**Core Purpose:** Real-time counting of highlighted/selected text directly in the menu bar, including words, characters, and all English parts of speech (nouns, verbs, adjectives, adverbs, pronouns, prepositions, conjunctions, interjections, determiners, etc.), configurable via app settings.

---

## 1. Competitive Landscape & Market Gap Analysis

Existing macOS menu bar utilities focus exclusively on raw text metrics (words, characters, sentences, reading time). None of the mainstream off-the-shelf macOS menu bar utilities natively count grammatical parts of speech (nouns, verbs, etc.) for highlighted text directly in the menu bar.

| Existing App | Developer / Publisher | How It Works | Key Limitation vs. LemmaGauge |
| :--- | :--- | :--- | :--- |
| **Count Macula** | Sam Shepherd | Free macOS menu bar app (macOS 14+) using Accessibility permissions to count highlighted words and characters live, with counting-rule settings and clipboard fallback. | Counts words and characters only; no part-of-speech (POS) counting. |
| **TextCount** | Arthur Smith | Minimalist macOS menu bar utility showing word, character, and sentence counts for selected text without manual pasting. | Counts raw text metrics only; no part-of-speech counting. |
| **PopClip** (with Word/Character Count extensions) | Pilotmoon Software (Nick Moore) | Floating popup bar next to the cursor on text selection with official Word Count, Character Count, and Line Count extensions. | Cursor popup rather than menu bar widget; no part-of-speech counting out of the box. |
| **WordService** | DEVONtechnologies | Free macOS Services utility triggered via right-click or keyboard shortcut (*Statistics*) to show word, character, line, and paragraph counts. | On-demand popup panel rather than live menu bar readout; no part-of-speech counting. |
| **Word Count: Menu Bar** | Maria Hollweck | Menu bar popover where users type or paste text for word, character, sentence, paragraph, and reading-time stats. | Requires typing/pasting; no live highlight tracking or part-of-speech counting. |

### Technical Feasibility Note (macOS Native)

- **On-device POS tagging:** Apple's built-in `NaturalLanguage` framework (`NLTagger` with `NLTagScheme.lexicalClass`) identifies English parts of speech (`.noun`, `.verb`, `.adjective`, `.adverb`, `.pronoun`, `.determiner`, `.particle`, `.preposition`, `.conjunction`, `.interjection`, `.number`, etc.) completely offline with zero external API calls.
- **Selection capture:** Live system-wide selection reading uses the macOS Accessibility API (`kAXSelectedTextAttribute`), with an optional clipboard/Service fallback for apps that do not expose Accessibility text selection. Note that Accessibility inspection of other apps requires careful architecture planning regarding Mac App Store App Sandbox constraints vs. direct notarized distribution (to be addressed in Phase 1 Architecture Planning).

---

## 2. Preliminary Trademark, Copyright & Brand Clearance Summary

**Clearance Date:** 13 December 2026  
**Target Nice Classes:**
- **Class 9:** Downloadable computer software, desktop/menu bar utilities, mobile applications, and browser extensions for text analysis and linguistic counting.
- **Class 42:** Software as a Service (SaaS) and non-downloadable online text/linguistic analysis tools (future cross-platform web/sync expansion).

### Naming Guardrails Applied
- **Avoid merely descriptive marks** (e.g., *WordSpeechCount*, *PartsCounter*): weak and prone to rejection under Section 41 of the Australian *Trade Marks Act 1995* and USPTO Section 2(e)(1).
- **Avoid crowded/conflicting roots:** Excluded `Gramm-*` (proximity to *Grammarly*), `Lex-*`/`Lexi-*` (heavily occupied by legal-tech marks in Class 9/42), and `Speech`/`Voice` (App Store confusion with dictation/transcription apps).
- **Copyright note:** Under Australian and international copyright law, short names, titles, and single invented words are not protected by copyright—brand protection comes from trademark registration (Class 9 & 42), common-law use / passing-off protection, and domain/store namespace reservation.

### Screened & Rejected Candidates (Conflicts Found)

| Candidate | Reason Rejected |
| :--- | :--- |
| **LexiPrism** | Active domain footprint (`lexiprism.com`) and crowded `Lexi-`/`Prism` Class 9/42 ecosystems. |
| **VerbaSift** | Existing AI productivity app in development by Vellum Digital. |
| **TallyMorph** | Existing Apple App Store utility app (*Tallymorph*). |
| **ProseGrain** | Existing Rust/Wasm AI text analysis web app (`prosegrain.com`) and GitHub repository. |
| **ProseGauge** | Used in Firefox/Android text-stats extension and LLM evaluation repositories on GitHub. |
| **MorphGauge** | Established gaming mechanic name (*MapleStory* Kaiser Morph Gauge). |
| **LexiGauge** | Phonetic near-miss conflict with existing GitHub compliance software *LexGauge*. |
| **LexiGrain** | Phonetic near-miss conflict with existing legal AI SaaS platform *LexGrain* (`lexgrain.com`). |
| **Parsetto** | Phonetic proximity to *PASETO* (security token standard) and *Parretto* (GitHub org). |

### 3 Cleared Naming Candidates

1. **LemmaGauge (Selected / Recommended)**
   - **Concept:** Combines *lemma* (the base dictionary form of a word) with *gauge* (a live measuring instrument).
   - **Clearance:** Inherently distinctive coined/suggestive mark in Nice Class 9 & Class 42. Preliminary web screening returned zero exact or phonetic conflicts (`LemmaGauge`, `LemaGauge`, `LemmaGage`) across IP Australia (ATMS), WIPO, USPTO, EUIPO, ASIC/ABN, Apple App Store, Google Play, Microsoft Store, Chrome Web Store, Edge Add-ons, WinGet, GitHub, and `.com`.
   - **Proposed Identifier:** `com.crispvanelabs.lemmagauge` / `lemmagauge`
   - **Trade-off:** Non-technical users learn "lemma" via the store subtitle (e.g., *LemmaGauge — Speech & Word Meter*).
2. **VerbaTally** (Runner-up)
   - **Concept:** Blends *verba* (Latin for "words") with *tally* (to count). Zero exact/phonetic conflicts found (`VerbaTally`, `VerbTally`, `VerboTally`).
3. **GlossaTally** (Runner-up)
   - **Concept:** Pairs *glossa* (Greek root for language/glossary) with *tally*. Zero exact/phonetic conflicts found (`GlossaTally`, `GlossTally`), though standalone *Glossa* has several small third-party software projects.

> **Legal & Official Registry Verification Notice:** Web-based research is a preliminary clearance screen, not formal legal advice. Before paying for trademark filing, domain registration, or public store launch, run a direct live phonetic/fuzzy check in IP Australia's TM Checker & Australian Trade Mark Search (ATMS) (Class 9 & Class 42 using Picklist terms), ASIC Business Names Register, WIPO Global Brand Database, USPTO Trademark Search, and EUIPO eSearch plus (or consult a registered Australian trade marks attorney).
