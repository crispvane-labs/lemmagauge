# Phase 3: 3-Way Adversarial Audit Triage Report — LemmaGauge (`v0.1.0-rc3`)

**Triage Date:** 13 December 2026  
**Baseline Audited:** `v0.1.0-rc2` (`19e3700`)  
**Auditors Reconciled:** `Antigravity Base` vs. `Claude Code` (71 tests, 2 HIGH / 15 MEDIUM / 16 LOW) vs. `Grok Build` (51 tests, 3 HIGH / 8 MEDIUM / 3 LOW)  
**Supply-Chain Verification:** Both return ZIPs contained zero compiled binaries (`.app`, `.dmg`, `.pkg`, `.dylib`, `.so`) and passed zero-PII inspection.

---

## 1. Accepted & Integrated Fixes (Consensus + High-Value Unique Findings)

| Area | Source(s) | Fix Integrated in `v0.1.0-rc3` |
| :--- | :--- | :--- |
| **Window-Closed Privacy Controls** | Claude H-1 | Introduced process-lifetime `AppRuntime` observing `UserDefaults.didChangeNotification` so toggling Clipboard Watch, Accessibility, Model, or Appearance in Settings takes effect immediately even when the main window is closed. |
| **Consent Versioning, Revocation & Cancellation** | Claude H-2, M-7; Grok H2 | Persisted disclosure version + original timestamp; re-checked authorization & loaded key strictly *after* debounce; cancelling in-flight tasks, clearing displayed AI sections, and purging cache on revoke/delete; removed `.defaultAction` from Consent Sheet accept button; added Gemini API Terms link and scrollable disclosure container. |
| **Password Field & Sensitive App Capture Guards** | Claude M-6, M-10, M-11; Grok H3 | Read `kAXSubroleAttribute` (`AXSecureTextField`), added `CFGetTypeID` check and `0.25s` `AXUIElementSetMessagingTimeout`, expanded password-manager vendor/helper family exclusions, updated clipboard baseline while paused so items copied during pause are never ingested on resume, and tagged LemmaGauge's own `Copy Report`/`Copy Diagnostic` pasteboard writes (`com.crispvanelabs.lemmagauge.own-copy`) so Clipboard Watch ignores self-copies. |
| **Prompt-Injection Fencing, Model Path & Redirect Security** | Claude M-1, M-2, M-3, M-4; Grok H1 | Case-insensitive, whitespace/attribute-tolerant opening & closing fence neutralization; strict `GeminiModelIDValidator` blocking path traversal; ephemeral `URLSession` with no-redirect delegate (`x-goog-api-key` never follows redirects or enters shared URL cache); local `429` `Retry-After` cooldown (integer & HTTP-date, 30s default / 600s cap) and stop-retry on `401`/`403` until key changes. |
| **Keychain Hardening & Per-Build Isolation** | Claude M-5, L-2; Grok M1, M3 | Atomic update-or-add upsert (never drops key on failed replace), `kSecAttrSynchronizable = false`, data-protection keychain with login-keychain fallback for unsigned dev builds, per-build bundle-ID service scoping with legacy migration, and ASCII header-safe key validation. |
| **Bounded AI Output, True LRU & Stale-Result Fix** | Claude M-8, M-9, L-1, L-3; Grok M2, M7, L3 | 1 MiB response cap, 25 items/section, string length caps, control/bidi character stripping, duplicate/reserved category dropping, unique item IDs, true LRU cache promotion on hit, immediate clearing of stale AI sections on text change, and visible truncation notices (`12,000` AI / `500,000` local). |
| **WCAG 2.2 AA Monochrome Contrast & Accessibility** | Claude M-12, L-5; Grok M4 | Raised Light/Dark outline contrast to `>= 3:1` (`MonochromeSpec` locked by unit tests), added visible keyboard focus outlines, added VoiceOver status announcements, and focused Help Viewer search field on `.onAppear`. |
| **Privacy Manifest & Policy Accuracy** | Claude L-6; Grok M5 | Updated `PrivacyInfo.xcprivacy` to declare `NSPrivacyCollectedDataTypeOtherUserContent` (unlinked, non-tracking, App Functionality) for optional BYOK Gemini mode; updated `PRIVACY.md` and static page draft to note that Keychain items survive app uninstall and must be deleted in Settings or Keychain Access. |
| **CI, Build Scripts, Pre-Commit Hook & SBOM** | Claude L-7–L-11; Grok M8, L1, L2 | Isolated Direct vs. MAS CI scratch paths + `nm` symbol check + push-only provenance attestation; `mktemp -d` & `--show-bin-path` in release scripts; self-contained fail-closed PII/secret check in `.githooks/pre-commit`; added `bom-ref` to `sbom.cdx.json`. |

---

## 2. Preserved Owner Decisions & Open Pre-Store Items

| Finding | Disposition | Rationale |
| :--- | :--- | :--- |
| **Menu Bar Alphabetical Row Order** (Grok M6, Claude M-15) | **Preserved per owner decision** | User explicitly requested moving `Settings` to the same row as `Help` and sorting peer menus alphabetically (`Edit | File | Help | Settings | View | Window`). Re-evaluate only if Mac App Store reviewers request standard trailing `Window | Help` order during review. |
| **No Manual "Analyzed Text" Box** (Claude M-15) | **Preserved per owner decision** | User explicitly requested removing the manual `Analyzed Text` box. MAS empty state now clearly instructs reviewers/users to use `Services → Analyze with LemmaGauge` or `Opt-In Clipboard Watch`. |
| **Developer ID G2 Signing & Notarization** (Claude M-13) | **Open (Phase 4/5 Release Gate)** | Local installs use ad-hoc signing; `scripts/notarize_direct_dmg.sh` is hardened (fails closed without Hardened Runtime or with `get-task-allow`) and ready for your Developer ID CA (G2) certificate before public distribution. |
| **GitHub Actions SHA Pinning** (Claude L-12) | **Open (Phase 4 Pre-Public Gate)** | Pin `actions/checkout` and `actions/attest-build-provenance` to exact commit SHAs before enabling public CI runs. |
