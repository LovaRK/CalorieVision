# ADR-018 — Onboarding, privacy manifest, accessibility pass

- **Status:** Accepted
- **Date:** 2026-11-16

## Decision

- **Onboarding:** one screen, shown once (`onboarding.completed` in UserDefaults). Three statements:
  a photo suggests and the user decides (calories only from food data), data stays on the iPhone
  (export/delete in Settings), goals and Health are optional. Nothing to configure.
- **Privacy manifest** (`App/PrivacyInfo.xcprivacy`): no tracking, no tracking domains, no collected
  data types (meals never leave the device; HealthKit writes go to the user's own Health store),
  one required-reason API: UserDefaults, reason `CA92.1` (app's own settings). GRDB ships its own
  manifest. The widget uses no required-reason API, so it has none.
- **Accessibility:** checked at the largest Dynamic Type size (accessibility-extra-extra-extra-large)
  in the Simulator. Fixes: onboarding title no longer splits the app name, icons stack above text at
  accessibility sizes. The chart's tap overlay is hidden from VoiceOver (the bars and the per-day list
  carry the same numbers).

## Not verified

- VoiceOver run-through on a device (only labels and structure were reviewed).
- Today chart, Log and History at the largest size with data present (data had been erased by the
  delete-all test); Today totals, the Health toggle, Settings, onboarding were seen and wrap cleanly.
- App Store privacy "nutrition label" answers (App Store Connect step, owner's account).
