# Phase 5 — shared rules (read before either brief)

- **Briefs:** `PHASE-5-BRIEF-1-CODEX-X1-X3.md` (build) and `PHASE-5-BRIEF-2-INDEPENDENT-REVIEW.md` (review). Owner's instruction: strict ownership, independent reviews, evidence-based acceptance.
- **Base:** `main` at the commit named in each brief. Progress **stays 61%** until acceptance evidence supports an increase.

## Who does what (no one reviews their own work)

| Work | Author | Reviewer |
|---|---|---|
| X1 CI fixes + macOS build/artifact | Codex (Brief 1) | Claude Code |
| X3 Hindi + Telugu localization | Codex (Brief 1) | Claude Code |
| C5, C1b, X6, X7, X8, X4 | Claude Code (already merged) | Independent reviewer (Brief 2): any agent or person who did **not** write them. Not Claude. A second Codex session is fine. |
| Integration of review logs, merges, status | Claude Code | — |

## Ownership (files nobody else may touch while the owner is working on them)

| Owner | Files |
|---|---|
| Brief 1 author | `.github/**`, `tools/ci-local.sh` (keep it identical in behaviour to CI), `tools/check_localizations.py` (new), localization resources (`**/*.xcstrings`), `docs/l10n/**`, and **only localization edits** in `App/**`, `Widget/**`, `MacApp/**`, `Sources/**` (string literals → localized keys, nothing else) |
| Brief 2 reviewer | Its own review branch, **docs only**: `docs/AGENT_LOG.md` entries and optional `docs/reviews/p5-*.md`. Throwaway probes live in its worktree and are not committed unless kept as review artifacts. |
| Claude Code (during this phase) | `docs/AGENT_LOG.md` review entries for X1/X3, `docs/PROJECT_STATUS.md`, merges. **No edits under `App/`, `Widget/`, `MacApp/`, `Sources/` until X3 is merged** (X3 touches nearly every file). Fixes for blocking findings from Brief 2 are made on separate `agent/claude/p5-fix-*` branches *after* X3 merges, or earlier only if they touch no localized file. |
| Frozen (nobody, without the owner's explicit approval) | `docs/golden/nutrition-vectors.json` (the 14 vectors), `docs/golden/nutrition-vectors.sha256`, `Tests/CVNutritionTests/Fixtures/golden_cases.json`, `NutritionVectorContractTests.swift`, `Sources/CVNutrition/NutritionCalculator*.swift`, existing migrations v1–v5 |

- **Separate worktrees, always:** `git worktree add ../CalorieVision-<role>-p5 -b <branch> <base>`. Never work in the shared checkout. Do not `git add -A` outside your own paths; add files by name.
- **Ledger:** append-only `docs/AGENT_LOG.md`. Each agent appends on its own branch; the integrator merges and keeps both sides on conflict.

## The push gate (pushing is prohibited until the owner approves)

- **Fact today:** the repository has **no `origin` remote**, and `.github/workflows/ci.yml` exists only on the unreviewed branch `agent/codex/ci`. Hosted CI cannot run until the owner (a) approves pushing and (b) creates a GitHub repository and adds it as `origin`. That is an owner action; no agent adds a remote or pushes.
- **Pre-push gate (local, now):** `tools/ci-local.sh` must print `CI-LOCAL: PASS` on the exact commit to be pushed. It runs the same checks CI runs: `swift build --build-tests` with 0 warnings, `swift test`, Python tests, golden vectors current **and frozen**, `xcodegen`, iOS build, macOS build.
- **Hosted gate (after the owner approves):** push, then the hosted run on the pushed head commit must pass. If it fails (for example the runner's Xcode is older than the local one), fix forward on a branch, re-run the local gate, and ask to push again; a failure is a finding, never something to skip or loosen.
- **Phase complete = both agents' work accepted by their reviewers AND hosted CI green on `main`.** Until then X1 stays "accepted locally, hosted CI not run".

## Verdicts and progress

- Verdict words (all reviews): `ACCEPTED`, `CHANGES_REQUESTED`, `BLOCKED`. Older log entries say `CHANGES NEEDED` = `CHANGES_REQUESTED`. `BLOCKED` = the reviewer could not verify (missing tool, no remote, no device) and says exactly what is missing.
- Findings are `blocking` or `nonblocking`. Any blocking finding means `CHANGES_REQUESTED`.
- **Progress moves only on merged, accepted work:** X3 +1.0 on acceptance; X1 +1.0 after acceptance **and** a green hosted run. The six Brief-2 items are already counted in 61%; if one comes back `CHANGES_REQUESTED` with a blocking finding, its points are removed until fixed and re-accepted.

## Final deliverables of the phase

1. The two briefs (these files). 2. Six independent review verdicts. 3. X1/X3 verification evidence and Claude Code's reviews of them. 4. An updated progress report in `docs/PROJECT_STATUS.md`.
