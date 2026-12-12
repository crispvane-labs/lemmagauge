# Third-Party Notices — LemmaGauge

**Baseline Date:** 13 December 2026

## 1. Third-Party Swift / Open-Source Packages
LemmaGauge currently has **zero external third-party Swift Package Manager, CocoaPods, or npm dependencies**. Its CycloneDX Software Bill of Materials ([sbom.cdx.json](./sbom.cdx.json)) reflects zero external package components.

## 2. Apple System Frameworks
LemmaGauge links exclusively against standard Apple macOS system frameworks (`Foundation`, `NaturalLanguage`, `Security`, `CryptoKit`, `SwiftUI`, `AppKit`, `ApplicationServices`, `Carbon`, and `Observation`) provided by the host operating system.

## 3. Optional User-Configured Google Gemini API
When the user explicitly enters their own Gemini API key in App Settings and grants affirmative opt-in consent (Apple App Review Guideline `5.1.2(i)`), LemmaGauge sends HTTPS REST requests directly to Google's Generative Language API (`generativelanguage.googleapis.com`). Use of the Gemini API is governed by the user's own API key and Google's applicable Gemini API Terms of Service. LemmaGauge is an independent project and is not affiliated with or endorsed by Google LLC or Alphabet Inc.
