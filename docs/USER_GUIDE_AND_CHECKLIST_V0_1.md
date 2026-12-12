# LemmaGauge — User Guide & Structured Tester Checklist (`v0.1 Prototype`)

**Build Version:** `0.1.0.0`  
**Target Platform & OS Version:** `macOS 15+ / macOS 26+ (Apple Silicon arm64)`  
**Test Environment:** `Clean macOS User Account / Local Developer Mac`  
**Baseline Date:** `2026-12-13`

---

## Part A — Visual User Guide (Step-by-Step Workflows)

1. **First-Run Launch & Zero-PII Local State:**
   - Launch `LemmaGauge`.
   - **Expected:** Opens cleanly in `< 2s` with zero account login wall, zero unexpected permission prompts, two menu bar widgets (`0 W` and `0 C`), and `AI: Offline Only` in the main window header.
2. **Core Workflow 1 — Live Highlight Word & Character Counting:**
   - *(Direct Channel)* Click **Grant Access…** in the banner or Settings (`⌘,`) to authorize macOS Accessibility access. Highlight text in Notes, Pages, TextEdit, or Safari.
   - *(Mac App Store Sandbox Channel)* Enable **Opt-In Clipboard Watch** in Settings (`⌘,`), use **Services → Analyze with LemmaGauge**, or paste into **Analyzed Text**.
   - **Expected:** Both menu bar widgets (`W` and `C`), Fixed Row 1 (`Word Count`), Fixed Row 2 (`Character Count`), and on-device numbered sections (`Mechanics of Writing vs. Speech` and `The Nine Parts of Speech`) update live.
3. **Core Workflow 2 — Optional BYOK Gemini Deep Linguistic Analysis:**
   - Open **Settings (`⌘,`)**, paste a personal Gemini Free API key into the `SecureField`, and click **Save to Keychain**.
   - Confirm status switches to `Consent Required`. Click **Review & Enable Consent…**, review the 4 disclosures, and click **I Understand & Enable Gemini Analysis**.
   - Highlight a multi-clause sentence or paragraph.
   - **Expected:** On-device metrics appear at `0 ms`; after ~700 ms debounce, relevant `[AI-Assisted (Gemini)]` categories merge alphabetically below Fixed Rows 1–2 as numbered lists, omitting irrelevant categories and plain-prose speech cues.
4. **Core Workflow 3 — Settings, Privacy Controls & Local Data Reset:**
   - Toggle either menu bar widget off/on independently in Settings (`⌘,`).
   - Switch Character Count Mode between Including Spaces and Excluding Spaces.
   - Click **Revoke** on AI Consent and **Delete** on the stored Keychain key.
   - **Expected:** Keychain secret is deleted and LemmaGauge returns cleanly to `Offline Only`.

---

## Part B — Structured Tester Verification Checklist

### 1. Clean-Install, Sandbox & Window Hygiene (Master Blueprint §5B)
- [ ] Tested on a **brand-new clean macOS user account** with zero missing-cache crashes.
- [ ] *(MAS Sandbox Build)* Activity Monitor confirms `Sandbox = Yes` and `Console.app` shows zero sandbox denials.
- [ ] *(Direct Build)* `lipo -info` confirms native `arm64` architecture; signed with `Developer ID CA (G2)` + Hardened Runtime + `notarytool` before release.
- [ ] **The "Invisible Window" Reopen Test:** Closing the main window via red `X` reopens cleanly via **both** clicking the Dock icon and **Window → Show LemmaGauge Report (`⌘0`)** (and from either menu bar widget).

### 2. Visual Layout, Responsiveness & WCAG 2.2 AA Accessibility
- [ ] Light Mode, Dark Mode, High Contrast, and Reduce Transparency render with legible contrast (`>= 4.5:1`).
- [ ] Resizing down to minimum window bounds (`520×480`) shows zero clipped buttons, truncated digits, or overlapping labels.
- [ ] Full keyboard navigation (`Tab` / `Shift+Tab` / `⌘,` / `⌘0` / `⇧⌘C` / `⌘Q`) and **VoiceOver** announce both menu bar widgets and all report rows clearly.

### 3. Security, Privacy & Resilience Edge Cases
- [ ] Focusing **Passwords**, **Keychain Access**, **Terminal**, or a webpage password field blocks capture and displays the non-intrusive paused notice without overwriting prior text.
- [ ] Airplane Mode / Wi-Fi Off degrades gracefully to on-device metrics with a clear non-blocking message (zero crashes or infinite spinners).
- [ ] Empty, whitespace-only, Emoji/Unicode, and oversized text selections are handled safely with zero freezes.

---

## Part C — 3-Stage macOS Shoestring Test Plan Sign-Off

1. **Stage 1 — Pre-Flight (\$0):** Release App Sandbox build verified on brand-new clean macOS user account + unused entitlements stripped + `swift test` / `XCTest` green.
2. **Stage 2 — TestFlight Beta (\$0):** MAS build uploaded to TestFlight for Mac, Beta App Review passed, volunteer Mac user wave completed.
3. **Stage 3 — Paid Independent Audit (~\$100–\$200, Touch ID gated):** 5 Mac testers on BetaTesting.com under private NDA via TestFlight link delivering recorded UX walkthroughs and structured bug reports.

| ID | Severity (`Blocker`/`High`/`Med`/`Low`) | Screen / Flow | Reproduction Steps | Expected vs. Actual | Vision-Aligned Disposition |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `T-01` | | | | | |

**Overall Verdict:** `[ ] PASS for Next Lifecycle Gate` / `[ ] HOLD — Requires Fix & Automated RC Re-Audit`
