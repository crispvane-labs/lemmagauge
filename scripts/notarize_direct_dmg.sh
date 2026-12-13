#!/usr/bin/env bash
set -euo pipefail

# Packages, signs (Developer ID CA G2), notarizes, and staples dist/LemmaGaugeDirect.app into a DMG.
# Usage:
#   CODESIGN_IDENTITY="Developer ID Application: <Your Org> (<TEAMID>)" \
#   NOTARY_KEYCHAIN_PROFILE="lemmagauge-notary" \
#   bash scripts/notarize_direct_dmg.sh

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/LemmaGaugeDirect.app"
DMG_PATH="${DIST_DIR}/LemmaGauge-macOS-arm64.dmg"
DMG_STAGE="$(mktemp -d "${TMPDIR:-/tmp}/lemmagauge-dmg-stage.XXXXXXXX")"
trap 'rm -rf "${DMG_STAGE}"' EXIT

if [[ -z "${CODESIGN_IDENTITY:-}" || "${CODESIGN_IDENTITY}" == "-" ]]; then
  echo "ERROR: Set CODESIGN_IDENTITY to your Developer ID Application (G2) certificate identity." >&2
  exit 1
fi

if [[ -z "${NOTARY_KEYCHAIN_PROFILE:-}" ]]; then
  echo "ERROR: Set NOTARY_KEYCHAIN_PROFILE (created via 'xcrun notarytool store-credentials')." >&2
  exit 1
fi

echo "==> Building signed Release arm64 bundle..."
CODESIGN_IDENTITY="${CODESIGN_IDENTITY}" bash "${ROOT_DIR}/scripts/build_release_apps.sh"

echo "==> Verifying Developer ID G2 signature & Hardened Runtime..."
codesign --verify --deep --strict --verbose=2 "${APP_BUNDLE}"
# Fail closed if the bundle is not actually signed with the hardened runtime or carries a debug entitlement.
if ! codesign -dv "${APP_BUNDLE}" 2>&1 | grep -q "flags=.*runtime"; then
  echo "ERROR: ${APP_BUNDLE} is not signed with the Hardened Runtime." >&2
  exit 1
fi
if codesign -d --entitlements - "${APP_BUNDLE}" 2>/dev/null | grep -q "get-task-allow"; then
  echo "ERROR: ${APP_BUNDLE} carries the get-task-allow debug entitlement." >&2
  exit 1
fi

echo "==> Creating compressed UDZO DMG..."
rm -f "${DMG_PATH}"
cp -R "${APP_BUNDLE}" "${DMG_STAGE}/LemmaGauge.app"
ln -s /Applications "${DMG_STAGE}/Applications"

hdiutil create \
  -volname "LemmaGauge" \
  -srcfolder "${DMG_STAGE}" \
  -ov -format UDZO \
  "${DMG_PATH}"
rm -rf "${DMG_STAGE}"

echo "==> Signing DMG with Developer ID G2..."
codesign --force --sign "${CODESIGN_IDENTITY}" --timestamp "${DMG_PATH}"

echo "==> Submitting DMG to Apple Notary Service..."
xcrun notarytool submit "${DMG_PATH}" \
  --keychain-profile "${NOTARY_KEYCHAIN_PROFILE}" \
  --wait

echo "==> Stapling notarization ticket to DMG..."
xcrun stapler staple "${DMG_PATH}"
xcrun stapler validate "${DMG_PATH}"

echo "==> Verifying Gatekeeper acceptance..."
spctl -a -t open --context context:primary-signature -vv "${DMG_PATH}"

echo "Notarized & stapled DMG ready: ${DMG_PATH}"
