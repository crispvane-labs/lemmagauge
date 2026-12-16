# LemmaGauge

A local-first, zero-PII macOS writer's assistive utility that displays dynamic live **Word Count** and **Character Count** of highlighted text as two independent widgets in the macOS menu bar, paired with a single main window displaying an alphabetically sorted, relevance-filtered linguistic and rhetorical report.

## Key Features

- **Two Independent Menu Bar Widgets:** Live Word Count (`W`) and Character Count (`C`) in the macOS menu bar, each independently toggleable in Settings (`⌘,`).
- **Single Main Report Window:**
  - **Fixed Top Row 1:** Word Count (instant offline on-device)
  - **Fixed Top Row 2:** Character Count (instant offline on-device; supports including/excluding spaces)
  - **Dynamic Categorized Body (Alphabetically Sorted, Relevant Features Only):** Displays numbered lists for only the categories and items relevant to the highlighted text across all 11 English linguistic and rhetorical domains.
- **Hybrid Local + Optional BYOK Gemini Engine:**
  - Word count, character count, graphemes/punctuation/whitespace, and **The Nine Parts of Speech** run 100% offline via Apple's `NaturalLanguage` framework (`NLTagger`).
  - Deeper syntactic, structural, discourse, and rhetorical categories run via a user-supplied **Gemini Free API key** (stored strictly in macOS Keychain, gated behind explicit Apple Guideline `5.1.2(i)` opt-in consent, 700 ms debounce, prompt-injection fencing, and a 20-entry SHA-256 LRU cache).
- **Dual-Channel macOS Architecture:**
  - **Direct Notarized (`Developer ID CA G2`):** Live cross-app Accessibility highlight tracking (`kAXSelectedTextAttribute`) with automatic exclusion of password managers, Terminal, and macOS Secure Input fields.
  - **Mac App Store (`App Sandbox = Yes`):** `NSServices` and opt-in Clipboard Watch (ignoring concealed pasteboard items).

## Build & Test (macOS `arm64`, Swift 6.2+)

```bash
swift build
swift test
swift run LemmaGaugeApp
```

## Governance, Privacy & Security

- **Privacy Policy:** See [PRIVACY.md](./PRIVACY.md)
- **Security Policy (EU CRA Art. 14):** See [SECURITY.md](./SECURITY.md)
- **Trademark & Brand Notice:** See [TRADEMARK_NOTICE.md](./TRADEMARK_NOTICE.md)
- **Software Bill of Materials (CycloneDX 1.5):** See [sbom.cdx.json](./sbom.cdx.json)
- **Prototype User Guide & Tester Checklist (`v0.1`):** See [docs/USER_GUIDE_AND_CHECKLIST_V0_1.md](./docs/USER_GUIDE_AND_CHECKLIST_V0_1.md)
- **License:** MIT License (see [LICENSE](./LICENSE)). Source code licensing grants no rights to use the `LemmaGauge` name, icons, or store listing assets.

## Official Website & Legal Documentation

- **Official Website:** [https://www.crispvanelabs.com/](https://www.crispvanelabs.com/)
- **Privacy Policy:** [https://www.crispvanelabs.com/lemmagauge-privacy](https://www.crispvanelabs.com/lemmagauge-privacy)
