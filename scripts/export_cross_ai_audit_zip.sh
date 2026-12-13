#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DIST_DIR="${ROOT_DIR}/dist"
STAGE_DIR="$(mktemp -d "${TMPDIR:-/tmp}/lemmagauge-cross-ai-stage.XXXXXXXX")"
trap 'rm -rf "${STAGE_DIR}"' EXIT
OUT_ZIP="${DIST_DIR}/lemmagauge-v0.1-source-audit.zip"

mkdir -p "${DIST_DIR}"
rm -f "${OUT_ZIP}"

# Copy strictly zero-PII source code, tests, docs, and compliance manifests (ZERO binaries/installers/.git)
cp -R \
  "${ROOT_DIR}/Package.swift" \
  "${ROOT_DIR}/Sources" \
  "${ROOT_DIR}/Tests" \
  "${ROOT_DIR}/Config" \
  "${ROOT_DIR}/Xcode" \
  "${ROOT_DIR}/Assets" \
  "${ROOT_DIR}/docs" \
  "${ROOT_DIR}/scripts" \
  "${ROOT_DIR}/.github" \
  "${ROOT_DIR}/.githooks" \
  "${ROOT_DIR}/README.md" \
  "${ROOT_DIR}/PRIVACY.md" \
  "${ROOT_DIR}/SECURITY.md" \
  "${ROOT_DIR}/TRADEMARK_NOTICE.md" \
  "${ROOT_DIR}/THIRD_PARTY_NOTICES.md" \
  "${ROOT_DIR}/LICENSE" \
  "${ROOT_DIR}/sbom.cdx.json" \
  "${STAGE_DIR}/"

cat <<'EOF' > "${STAGE_DIR}/AUDIT_BRIEF.md"
# Adversarial Security, Store-Certification & UX Source Audit Brief — LemmaGauge

## 1. Scope & Strict Source-Only Provenance Boundary (SLSA / Microsoft SDL)
You are acting as an independent adversarial security, platform-compliance, and UX reviewer for `LemmaGauge` (`Apple macOS Dual-Channel: Direct Notarized Developer ID G2 + Mac App Store App Sandbox`).

**Non-Negotiable Supply-Chain Rules:**
1. **Zero Compiled Binaries in Return Packet:** Do NOT return compiled installers, binaries, or archive bundles (`.app`, `.pkg`, `.dmg`, `.ipa`, `.dylib`, `.so`). Delete any temporary smoke-test binaries before packaging your response.
2. **Zero-PII & Neutral Attribution:** Keep all source files, comments, fixtures, and markdown reports 100% free of personal names, personal emails, local user-home filesystem paths, and secrets. Preserve `LemmaGauge Contributors <contributors@users.noreply.github.com>`.
3. **Zero Unverified Dependencies or Weakened Guardrails:** Do not add unpinned third-party dependencies, do not weaken App Sandbox / Hardened Runtime / Keychain accessibility, and do not introduce dynamic string execution or remote scripts.

## 2. Required Audit Dimensions
1. **Security & Concurrency Safety:** Audit Swift 6.2 strict concurrency, `KeychainSecretStore`, `SensitiveAppFilter`, `GeminiFreeClient` prompt-injection fencing (`<highlighted_text>`), `x-goog-api-key` header hygiene, LRU cache bounds, and `429`/offline fallback.
2. **Apple Store-Rejection Traps:** Audit Guideline `2.4.5` (MAS `#if MAC_APP_STORE` sandbox isolation vs. Direct Accessibility), `5.1.2(i)` explicit third-party AI opt-in consent, `2.5.19` zero hidden features, `PrivacyInfo.xcprivacy` (`CA92.1`), and macOS "Invisible Window" Dock + menu reopen behavior.
3. **Accessibility & UX Edge Cases:** Audit WCAG 2.2 AA compliance (VoiceOver labels, keyboard navigation, contrast, Light/Dark Mode, Reduce Transparency, empty/Unicode/oversized input).
4. **Automated Test Coverage:** Run `swift test` and write regression tests for any defect fixed.

## 3. Required Return ZIP Structure
Return a clean source-only ZIP (`lemmagauge-audit-return.zip`) containing ONLY:
- `AUDIT_REPORT.md` — Severity-ranked findings (`CRITICAL`, `HIGH`, `MEDIUM`, `LOW`), root cause, file/line references, and verification output.
- `patches/recommended_fixes.diff` — Clean unified Git diff (`git diff`) ready for 3-way adversarial review.
- `audited_src/` — Updated zero-PII source and unit test files (zero build caches or binaries).
EOF

# Remove any stray .DS_Store files before zipping
find "${STAGE_DIR}" -name ".DS_Store" -delete

# Fail closed if any compiled artifact slipped into the stage (source-only supply-chain rule).
if find "${STAGE_DIR}" \( -name "*.app" -o -name "*.dmg" -o -name "*.pkg" -o -name "*.ipa" \
  -o -name "*.dylib" -o -name "*.so" -o -name ".build" \) -print -quit | grep -q .; then
  echo "ERROR: compiled artifact found in audit stage; refusing to create the ZIP." >&2
  exit 1
fi

(cd "${STAGE_DIR}" && zip -r -q "${OUT_ZIP}" .)

echo "Created source-only Cross-AI Audit ZIP: ${OUT_ZIP}"
