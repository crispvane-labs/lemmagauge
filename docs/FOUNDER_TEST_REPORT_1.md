# Founder Test Report #1 — LemmaGauge (`v0.1.0-rc0`)

**Test Date:** 2026-12-13  
**Platform:** macOS (`arm64` Apple Silicon)  
**Primary Installed Build:** `/Applications/LemmaGauge.app` (Direct Channel — Live Accessibility Highlighting + AppIcon + Hardened Runtime)  
**Sandbox Companion Build:** `dist/LemmaGaugeMAS.app` (Mac App Store Channel — `com.apple.security.app-sandbox = true`)

---

## 1. Main Admin Account Verification Checklist (`/Applications/LemmaGauge.app`)

- [ ] **Launch & App Icon:** Open `LemmaGauge` from `/Applications` (or Spotlight). Confirm the custom indigo/teal gauge icon appears in Finder and the Dock, and the app opens in `< 2s` with `0 W` and `0 C` in the macOS menu bar.
- [ ] **Live Highlighting (Direct Channel):** Click **Grant Access…**, enable `LemmaGauge` in *System Settings → Privacy & Security → Accessibility*, then highlight text in **Notes**, **Pages**, or **Safari**. Confirm both menu bar widgets and the single main report window update live.
- [ ] **Fixed Top Rows & Alphabetical Numbered Report:** Confirm Row 1 is `Word Count`, Row 2 is `Character Count`, and below them only relevant categories appear in alphabetical order with numbered lists (`1.`, `2.`, ...).
- [ ] **Sensitive-App & Password Protection:** Highlight text in **Terminal** or **Passwords** (or focus a password field). Confirm LemmaGauge pauses capture without overwriting the previous report.
- [ ] **BYOK Gemini Free Key & `5.1.2(i)` Opt-In:** In `Settings (⌘,)`, save a Gemini Free API key to Keychain, confirm status reads `Consent Required` until you accept the 4-point consent sheet, then test a rhetorical sentence and verify `[AI-Assisted (Gemini)]` categories merge alphabetically after ~700 ms debounce.
- [ ] **"Invisible Window" Reopen Test:** Close the main window with red `X`, click the **Dock icon** (confirm it reopens), close again, and test **Window → Show LemmaGauge Report (`⌘0`)** and clicking a menu bar widget.
- [ ] **Accessibility & Appearance:** Test **Light Mode**, **Dark Mode**, **Reduce Transparency**, and resizing to `520×480` minimum width/height.
- [ ] **Offline Resilience:** Turn **Wi-Fi Off**, highlight new text, and confirm instant on-device counts with a clean non-blocking offline notice.

---

## 2. Companion MAS Sandbox Verification (`dist/LemmaGaugeMAS.app`)

- [ ] Launch `dist/LemmaGaugeMAS.app` (on main account and later on a brand-new clean macOS user account per Stage 1 of the macOS Shoestring Test Plan).
- [ ] Open **Activity Monitor** → confirm **`Sandbox = Yes`** for `LemmaGauge`.
- [ ] Confirm **zero Accessibility banner/prompts**, working **Opt-In Clipboard Watch**, and clean `Console.app` logs (zero sandbox denials).

---

## 3. Defects & Polish Log

| ID | Severity (`Blocker`/`High`/`Med`/`Low`) | Channel (`Direct`/`MAS`) | Observation / Reproduction | Status |
| :--- | :--- | :--- | :--- | :--- |
| `F1-01` | | | | |

**Overall Verdict:** `[ ] PASS — Proceed to Phase 3 Cross-AI Audit` / `[ ] HOLD — Fix Defects First`
