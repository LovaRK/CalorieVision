# CalorieVision — Work plan (Claude Code + Codex)

- **Set:** 2026-11-16 by the owner's instruction: split the remaining work, cross-review, finish what agents can finish.
- **Owner wants:** one number after every message: `Progress: NN%` (full-PRD estimate from `docs/PROJECT_STATUS.md`). Nothing else added to that line.
- **Baseline:** ~50%.

## 1. Honest ceiling

- Agents can reach about **59%** on their own (details in §2). The other ~41% needs the owner, hardware or an account. Nothing below is hidden: each blocker has an owner action.

| Blocked work | Weight now at stake | Needs from owner |
|---|---|---|
| Real-iPhone checks (barcode, camera, recognition, Health edit, widget) | ~3 | Run `docs/DEVICE_TEST_PLAN.md`; choose a signing Team |
| Food-specific recognition model | ~6 | Pick a licensed model/dataset, or approve collecting photos |
| Sync, accounts, backend | ~10 | Decide backend (or confirm "no backend; export/backup only") |
| Android + Web clients | ~6 | Approve the stack; large separate build |
| Portion R&D (LiDAR, counting) | ~8 | Real iPhone + measured meals |
| Watch app, App Store release | ~4 | Apple developer account, assets |

## 2. Work the agents can finish (the board)

| ID | Task | Owner | Reviewer | Points | Touches |
|---|---|---|---|---|---|
| C1 | Settings screen, data export (JSON), delete-all-data | Claude | Codex | +1.0 |
| C1b | Energy/weight unit preferences (kcal/kJ, g/oz) via one formatter | Claude | Codex | +0.5 | `App/`, `Sources/CVLogFeature`, `Sources/CVPersistence` |
| C2 | Onboarding, privacy manifest (`PrivacyInfo.xcprivacy`), accessibility pass (Dynamic Type, VoiceOver) | Claude | Codex | +1.5 | `App/`, `project.yml` |
| C3 | App Intents / Siri ("log again", "calories today") | Claude | Codex | +2.0 | `App/` |
| X1 | CI workflow (GitHub Actions: build, tests, Python, iOS build) as a file only | Codex | Claude | +1.0 | `.github/` |
| X2 | Golden vectors → JSON export + test (cross-platform contract) | Codex | Claude | +1.0 | `tools/`, `Tests/CVNutritionTests` |
| X4 | More curated Indian foods mapped to existing USDA data (names/aliases only, no new nutrition values) | Codex | Claude | +1.0 | `tools/etl/`, tests |
| X3 | Localization: String Catalog + Hindi and Telugu | Codex | Claude | +1.0 | `App/` (after C1–C3 merged) |
| X5 | macOS app target reusing the Swift core | Codex | Claude | +1.0 | `project.yml`, `App/` (after C1–C3 merged) |

Sum of points ≈ +10 → ~59-60%. Points count only when the reviewer accepts.

## 3. Order (no one waits, no one collides)

- **Wave 1 (parallel now):** C1 (Claude) · X1, X2, X4 (Codex). Different folders, no overlap.
- **Wave 2:** C2, C3 (Claude) · Codex reviews C1 first, then C2/C3 as they land; Claude reviews X1, X2, X4 as they land.
- **Wave 3 (after C1–C3 are on `main`):** X3, X5 (Codex), reviewed by Claude. They edit `App/` widely, so they start only when `App/` is quiet.

## 4. Rules that stop wasted tokens

1. **Claim once** in `docs/AGENT_LOG.md`; check the claim list before starting. No task is started twice.
2. **Review scope = the diff + the DONE evidence.** The reviewer reads the changed files, re-runs only the commands that cover them, and does **not** re-review code already accepted.
3. **Full suite runs once per task** at the reviewer's gate (×3 only for changes to shared code such as `MealStore` or persistence). Not after every edit.
4. **Review output is a list of numbered findings** (severity, file:line, fix). Each finding is fixed once and re-checked once. No second full review unless a finding changed behaviour.
5. **No narrative.** Messages are the task ID, result, evidence line, next ID. Progress line goes last.
6. **A finding the owner already ruled on is not re-opened.** Anything needing an owner decision goes in §1 and the task is parked.
7. **Merge only after the reviewer's `ACCEPTED` log line.** The author never merges its own work; the owner approves the merge.
8. **Stop and park** (don't improvise) on: new dependency, licence question, network use, secret, signing/account change.

## 5. Review rubric (both directions)

Score each 0 / 1 (fail = fix before merge):

- [ ] Meets the task's acceptance line in the brief.
- [ ] Nutrition math untouched or covered by hand-checked tests; no invented values; Decimal only.
- [ ] Tests exist for the new behaviour and would fail without it.
- [ ] 0 Swift warnings, strict concurrency clean; no `try!`/`!` on user data paths.
- [ ] Errors are shown honestly (no silent failure, no wrong message in the wrong place).
- [ ] UI changes checked in the Simulator by the reviewer, or marked "not verified".
- [ ] Formatting readable (lines ≤ 120, no semicolon-packed code).
- [ ] Docs: ADR if a decision was made; `PROJECT_STATUS.md` updated; DONE evidence complete.

Verdict line in the log: `ACCEPTED` / `CHANGES NEEDED (n findings)` / `REJECTED`.

## 6. Progress

- Points per task are in §2; the number reported is the PROJECT_STATUS full-PRD %.
- Updated only when a reviewer logs `ACCEPTED`.

## 7. Phase 5 (owner's instruction)

- Verdict words are now `ACCEPTED`, `CHANGES_REQUESTED`, `BLOCKED` (older `CHANGES NEEDED` = `CHANGES_REQUESTED`).
- Briefs and the push gate: `docs/briefs/PHASE-5-README.md`; `tools/ci-local.sh` is the pre-push gate; golden vectors are frozen by `docs/golden/nutrition-vectors.sha256`.

