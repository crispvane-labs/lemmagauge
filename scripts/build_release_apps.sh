#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DIST_DIR="${ROOT_DIR}/dist"
SCRATCH_BASE="${LEMMAGAUGE_SCRATCH_BASE:-/tmp/lemmagauge-release}"
SIGN_IDENTITY="${CODESIGN_IDENTITY:--}"

mkdir -p "${DIST_DIR}"

build_channel() {
  local channel="$1"
  local app_name="$2"
  local bundle_id="$3"
  local entitlements="$4"
  local extra_swift_flag="$5"

  local scratch_dir="${SCRATCH_BASE}/${channel}"
  local app_bundle="${DIST_DIR}/${app_name}.app"
  local contents_dir="${app_bundle}/Contents"
  local macos_dir="${contents_dir}/MacOS"
  local resources_dir="${contents_dir}/Resources"

  echo "==> Building Release arm64 binary for ${app_name} (${channel})..."
  local build_args=(
    swift build
    -c release
    --arch arm64
    --disable-sandbox
    --scratch-path "${scratch_dir}"
    --cache-path "${SCRATCH_BASE}/spm-cache"
    --config-path "${SCRATCH_BASE}/spm-config"
    --security-path "${SCRATCH_BASE}/spm-security"
  )
  if [[ -n "${extra_swift_flag}" ]]; then
    build_args+=(-Xswiftc "${extra_swift_flag}")
  fi

  CLANG_MODULE_CACHE_PATH="${SCRATCH_BASE}/clang-cache" "${build_args[@]}"

  local bin_path="${scratch_dir}/arm64-apple-macosx/release/LemmaGaugeApp"
  if [[ ! -f "${bin_path}" ]]; then
    bin_path="${scratch_dir}/release/LemmaGaugeApp"
  fi

  rm -rf "${app_bundle}"
  mkdir -p "${macos_dir}" "${resources_dir}"

  cp "${bin_path}" "${macos_dir}/LemmaGauge"
  chmod +x "${macos_dir}/LemmaGauge"
  cp "${ROOT_DIR}/Sources/LemmaGaugeApp/PrivacyInfo.xcprivacy" "${resources_dir}/PrivacyInfo.xcprivacy"
  if [[ -f "${ROOT_DIR}/Assets/AppIcon.icns" ]]; then
    cp "${ROOT_DIR}/Assets/AppIcon.icns" "${resources_dir}/AppIcon.icns"
  fi

  sed \
    -e "s|\$(EXECUTABLE_NAME)|LemmaGauge|g" \
    -e "s|\$(PRODUCT_BUNDLE_IDENTIFIER)|${bundle_id}|g" \
    "${ROOT_DIR}/Config/Info.plist" > "${contents_dir}/Info.plist"

  echo "==> Signing ${app_name}.app with entitlements (${entitlements})..."
  codesign --force --deep --options runtime \
    --entitlements "${ROOT_DIR}/${entitlements}" \
    --sign "${SIGN_IDENTITY}" \
    "${app_bundle}"

  echo "==> Verifying architecture & code signature for ${app_name}.app..."
  lipo -info "${macos_dir}/LemmaGauge"
  codesign --verify --deep --strict --verbose=2 "${app_bundle}"
}

build_channel "direct" "LemmaGaugeDirect" "com.crispvanelabs.lemmagauge.direct" "Config/LemmaGaugeDirect.entitlements" ""
build_channel "mas" "LemmaGaugeMAS" "com.crispvanelabs.lemmagauge" "Config/LemmaGaugeMAS.entitlements" "-DMAC_APP_STORE"

echo "Release bundles ready in ${DIST_DIR}:"
ls -ld "${DIST_DIR}/LemmaGaugeDirect.app" "${DIST_DIR}/LemmaGaugeMAS.app"
