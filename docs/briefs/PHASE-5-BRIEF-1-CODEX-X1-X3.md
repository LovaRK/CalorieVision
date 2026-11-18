# Brief 1 — Codex: X1 (CI) then X3 (Hindi + Telugu)

- **Author:** Codex. **Reviewer:** Claude Code (reviews X1 and X3 separately). **Base:** `main` @ the commit of this brief (docs-only on top of `19701c0`).
- **Read first:** `docs/briefs/PHASE-5-README.md` (ownership, push gate, verdicts), `AGENTS.md`, `docs/QUEUE.md`, `docs/WORK_PLAN.md` §4–5.
- **Worktree:** `git worktree add ../CalorieVision-codex-p5 -b agent/codex/p5-x1 main` for X1; `agent/codex/p5-x3` (from `main` after X1 is merged) for X3. Never the shared checkout.

## Hard constraints

- **No push. No self-approval. No unrelated refactoring.** Commit as `PL <plovark@gmail.com>`. Do not add a remote.
- **The 14 golden nutrition vectors are frozen.** Do not edit `docs/golden/*`, `golden_cases.json`, `NutritionVectorContractTests.swift` or the calculator. If a task seems to need it: stop and ask the owner.
- English behaviour is unchanged: every existing test and every English string stays exactly as it is.
- Only localization edits in source files (replace a user-facing literal by a localized key). No layout, naming or logic changes.
- Claude Code makes no edits under `App/`, `Widget/`, `MacApp/`, `Sources/` while you work; you make no edits to `docs/PROJECT_STATUS.md` (integrator's file).
- Stop and ask on: new dependency, licence question, network, secret, signing/account change, anything needing the owner. Park the item with one log line and continue.

## Part A — X1: CI (do this first, merge it before X3)

Start from the existing branch `agent/codex/ci` (commits `b0875ad`, `41b8753`): rebase it onto `main` (own branch only).

| # | Step | Acceptance (evidence required) |
|---|---|---|
| A1 | Fix review finding F1: the iOS build must not name `iPhone 17`. | CI builds with `-destination 'generic/platform=iOS Simulator'`. Local `AGENTS.md` command is unchanged. |
| A2 | Fix F2: add `timeout-minutes: 45` and `concurrency` with `cancel-in-progress: true`. | Both present in the YAML. |
| A3 | Make CI run `tools/ci-local.sh` (already on `main`) so local and hosted checks cannot drift. Pass `IOS_DESTINATION` / `MAC_DESTINATION` via `env`. | The workflow's checks and `tools/ci-local.sh` are the same commands; list both side by side in the log. |
| A4 | Pin the toolchain: choose the Xcode on the runner explicitly (`xcode-select` to a named version), pin every third-party action by full commit SHA, `permissions: contents: read`, no secrets. | YAML shows the pins; log names the Xcode version chosen and why. |
| A5 | **macOS build verification:** the CI run builds `CalorieVisionMac` (`platform=macOS`). | `tools/ci-local.sh` step 7 passes locally; the workflow reaches the same step. |
| A6 | **Artifact generation:** upload (a) the build/test logs, (b) the `.xcresult` if produced, (c) a zip of the unsigned `CalorieVisionMac.app`; 14-day retention; `actions/upload-artifact` pinned by SHA; `if: always()` for the logs. | YAML shows the three uploads. Locally produce the same zip and log its size and `unzip -l` head. |
| A7 | Trigger on `push` and `pull_request`. | YAML. |
| A8 | **Run all CI-equivalent checks locally** on the final commit. | `tools/ci-local.sh` → `CI-LOCAL: PASS`; paste the summary lines (0 warnings ×3, XCTest count, Swift Testing runs, Python OK, `nutrition-vectors.json: OK`, iOS and macOS builds). |
| A9 | **Prove it can fail:** introduce (1) a Swift warning, (2) a failing test, (3) a one-character change to a golden vector, one at a time in a throwaway copy. | The script ends `CI-LOCAL: FAIL` each time; log the three outputs; restore. |
| A10 | Validate the YAML (`actionlint` if installed, else a parse plus a walk of every `run:` line executed locally). | Output pasted. |
| A11 | Hosted run | Record `NOT RUN: no origin remote, push not approved`. Do not claim a hosted pass. |

Known risk to state in the log, not hide: the runner's Xcode may be older than the local one. If you can see from the code that something needs a newer SDK, say so.

**Request review:** log a `DONE` entry (template below) and stop work on X1. Claude Code reviews it and merges it.

## Part B — X3: Hindi (`hi`) and Telugu (`te`) localization (start after X1 is merged)

### Scope

- **In:** every user-facing string in `App/`, `MacApp/`, `Widget/`; App Intents titles, phrases, dialogs; `NSCameraUsageDescription` and `NSHealthUpdateUsageDescription` (via `InfoPlist.xcstrings`); user-facing text from the Swift packages that reaches the UI (`LocalizedError.errorDescription` in `CVDomain`/`CVLogFeature`, `SpokenSummary`, "meal(s)"/"day(s)" text, banners). Use `String(localized:…, bundle: .module)` with a String Catalog per package target (add the resource to `Package.swift`).
- **Out:** food names, aliases and nutrition numbers from the database; the unit symbols `kcal`, `kJ`, `g`, `oz` (international symbols stay as they are); ADRs and docs; log text.
- **Languages:** base `en`; add `hi` and `te`. Use String Catalogs (`.xcstrings`).

### Steps and acceptance

| # | Step | Acceptance (evidence required) |
|---|---|---|
| B1 | Inventory every user-facing literal first. | A list in `docs/l10n/INVENTORY.md` (file → key count). |
| B2 | Glossary for consistency (calories, goal, meal, template, favorite, serving, Health, export, import, delete, settings…). | `docs/l10n/GLOSSARY.md` with hi and te terms. |
| B3 | Move literals to catalogs; **English values byte-identical to today**. | All existing tests pass unchanged (169 XCTest, Swift Testing 29+2+20); iPhone English screenshot of Today matches the pre-change one. |
| B4 | Translate to `hi` and `te`. Anything you are not sure of is marked `needs_review` in the catalog and listed in `docs/l10n/NEEDS_REVIEW.md`; nothing machine-written is marked `translated` without that list. | No empty values; counts of `translated` vs `needs_review` per language in the log. |
| B5 | **Pluralization:** use catalog plural variations (`one`/`other`) for counts ("N meals", "N saved meals … is/are", "N days", "Added N meals"). | A Swift test formats 0, 1, 2, 5 and 21 in `en`, `hi`, `te` using an explicit `Locale` and the module bundle; the expected strings are written by hand in the test. |
| B6 | **Formatting:** numbers and dates follow the locale; digits stay Western (0–9) in `hi_IN` and `te_IN`; amounts like `1,356 kJ`, `11.6 g left`, `Nov 15` render without clipping or mixed scripts that break. | Screenshots + a test that the displayed number strings parse back to the same `Decimal`. |
| B7 | **English fallback:** a key missing in `hi`/`te` shows English, never the key. | A test using a bundle that lacks one key; plus `tools/check_localizations.py` (below) fails if a key is missing. |
| B8 | New script `tools/check_localizations.py`, wired into `tools/ci-local.sh` and CI. | Checks: every key has `en`, `hi`, `te`; no stale keys; no `translated` state with empty value; a heuristic scan finds no user-facing `Text("…")`/`Label("…")`/`Button("…")`/`.navigationTitle("…")` literal outside the catalog (allow-list for symbols in the script). Include a negative test. |
| B9 | **Simulator evidence** in `hi` and `te` (`-AppleLanguages "(hi)" -AppleLocale hi_IN`, same for `te`): Onboarding, Today (with data and a goal), Log search, Amount entry with My measures, Save screen (When picker), History, Edit, Settings, import confirmation, Goals editor, error banner. Repeat Today and Settings at the largest accessibility text size. Also the double-length pseudolanguage. | ≤ 14 JPEGs (≤ 150 KB each) in `docs/l10n/evidence/` named `<screen>-<lang>[-ax5].jpg`; the log lists them and any clipping found and fixed. |
| B10 | macOS app in `hi` (launch, Today, Settings). | Screenshot and the launch command. |
| B11 | Siri/Shortcuts: both intents' titles and phrases extracted for `hi`/`te`. | `Metadata.appintents` contents quoted in the log. |
| B12 | Full verification | `tools/ci-local.sh` → `CI-LOCAL: PASS` (includes the new localization check); `swift test` ×3. |

### Not required, but say so in the log if true

- Phrases Siri cannot yet recognise in `hi`/`te`; Right-to-left is not relevant to these two languages.
- Text that grows more than ~40% in a language and was shortened.

**Request review:** `DONE` entry, then stop. Claude Code reviews X3 separately from X1.

## `DONE` entry template (append to `docs/AGENT_LOG.md` on your branch)

```
### <date time> · DONE · Codex
- Task: X1 | X3 — <title>
- Branch / commits: <branch>, <hashes>, based on main <hash>
- Files changed: <list>
- Evidence (commands + results, not summaries): tools/ci-local.sh → <PASS/FAIL lines>; swift test ×3 → <counts>; check_localizations → <output>; screenshots → <paths>
- Negative tests: <what you broke and what failed>
- Not verified / not run: <hosted CI, native-speaker review, real device…>
- Known risks: <runner Xcode, text growth…>
```

## What “done” means for Brief 1

- X1: reviewed `ACCEPTED` by Claude Code, merged locally, `tools/ci-local.sh` PASS on the merged commit, **hosted run recorded as not run** until the owner approves a push and adds `origin`. Points count after a green hosted run.
- X3: reviewed `ACCEPTED`, merged locally, `needs_review` list handed to the owner for a native-speaker check. +1.0 on acceptance.
