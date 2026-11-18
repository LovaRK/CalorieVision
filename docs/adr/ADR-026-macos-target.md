# ADR-026 — macOS app target (X5)

- **Status:** Accepted (development build; not yet distributable)
- **Date:** 2026-11-17 (implemented by Codex, ADR added by Claude Code at review)

## Decision

`CalorieVisionMac` is a macOS app target that reuses the Swift core and the shared SwiftUI views from `App/`
(Today, Log, History, goals, settings, export/import, onboarding, units, custom measures).

- **Shared, not forked:** the same `AppComposition`, stores, SQLite database layout and privacy manifest. Platform
  differences are small helpers (`decimalKeyboard()`, `inlineNavigationTitle()`) and `#if os(macOS)` toolbar variants.
- **Camera features are explicit stubs:** packet scanning and meal-photo recognition show "available on iPhone"
  (`MacApp/MacCaptureUnavailableView.swift`); the iPhone-only Vision/camera files are excluded from the Mac target.
  Search and manual logging are the Mac logging paths.
- **Health is hidden:** `HKHealthStore.isHealthDataAvailable()` is false on this Mac, so `HealthKitSync` reports
  `.unavailable` and the toggle does not appear. No HealthKit entitlement is requested for the Mac.
- **No widget and no App Group on the Mac** in this release (Siri/Shortcuts intents are compiled in with the shared app code).
- **Onboarding** is a sheet instead of a full-screen cover.

## Limits (owner decisions before any Mac release)

- Built with ad-hoc signing and **no App Sandbox**, so it stores data under the user's Library like a development
  tool. A Mac App Store build needs the sandbox with user-selected-file access (import/export), a signing Team,
  and an icon.
- Data does not sync between iPhone and Mac (no backend, ADR-005 offline-first). Export/import moves it by hand.
- Interactive logging on the Mac was **not** exercised in review (launch, window and tabs were); no CI job builds it.
