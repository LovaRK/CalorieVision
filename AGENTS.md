# AGENTS.md — rules for every coding agent on CalorieVision

Applies to: Claude Code, DeepSeek Harness (DSH), OpenCode, Antigravity, Codex, and any other agent.
`CLAUDE.md` and `GEMINI.md` only point here. If anything conflicts, this file wins; the owner's instructions win over this file.

## 1. Read first (every session)

1. `docs/PROJECT_STATUS.md` — where the project is, what's done/not done
2. `docs/AGENT_LOG.md` — who is working on what (claimed tasks), latest evidence
3. `docs/adr/` — decisions already made; don't re-decide them silently
4. `docs/PRD.md` — the product requirements (owner to add)

## 2. Roles (default; owner can change)

| Agent | Role |
|---|---|
| Claude Code | Architect, reviewer, integrator; implements complex tasks; verifies every other agent's evidence before merge |
| DeepSeek Harness (DSH) | Implementer for well-specified tasks (brief + acceptance tests given) |
| OpenCode | Implementer / test writer for isolated modules |
| Antigravity | UI prototypes, web/Android exploration tracks |
| Others | Read-only research or tasks explicitly assigned in the log |

- One task = one agent = one branch. Two agents never edit the same files at the same time.

## 3. Workflow

1. **Claim:** add a `CLAIM` entry to `docs/AGENT_LOG.md` (task, agent, branch, files you will touch). Check no open claim overlaps your files.
2. **Branch:** `agent/<agent>/<short-task>` (use a git worktree if another agent is active). Never work on `main` directly.
3. **Build** in small steps; run tests often.
4. **Prove:** add a `DONE` entry with evidence (section 5). No evidence = not done.
5. **Review:** Claude Code (or the owner) re-runs the evidence commands and merges. The implementing agent does not merge its own work.
6. **Update** `docs/PROJECT_STATUS.md` tables if a requirement changed state.

## 4. Non-negotiable project rules

- **Never invent nutrition values.** Calories/macros come only from the food database via `NutritionCalculator`. Test data must be named `... (TEST VALUE)`.
- **AI proposes, code calculates, the user confirms.** No model output ever becomes a calorie number directly.
- **Decimal only** for nutrition math (never Double/Float); half-up rounding (ADR-005).
- **Offline-first.** No network calls in the app without an ADR and owner approval. No cloud AI in the app without explicit owner approval.
- **Migrations are append-only** (`UserDatabase`); never edit a shipped migration.
- **Data licences:** only CC0/permissive sources unless an ADR approves (Open Food Facts/ODbL is pending).
- **No secrets** (API keys, tokens) in the repo, logs, or chat. Don't print keys.
- **Git:** repo-local identity `PL <plovark@gmail.com>` (already configured). Never change global git config. Never push, force-push, or rewrite history without owner approval.
- **Don't add dependencies** without an ADR. Pin exact versions (e.g. GRDB `exact: "7.12.0"`).
- **Swift 6 strict concurrency, zero warnings.**
- Every new decision → a new ADR in `docs/adr/` (next number: ADR-014).

## 5. Evidence ("proof of done") — required in every DONE entry

- Commit hash(es) and branch
- Exact commands run + their summary lines:
  - `swift build --build-tests` → warnings count (must be 0)
  - `swift test` → XCTest executed/failures + Swift Testing run lines
  - `python3 -I -m unittest discover -s tools/etl/tests` (if ETL touched)
  - iOS build (if `App/` touched):
    `xcodegen generate && xcodebuild -project CalorieVision.xcodeproj -scheme CalorieVision -destination 'platform=iOS Simulator,name=iPhone 17' build` → 0 Swift warnings
- Numbers checked by hand for any nutrition change (e.g. "1½ katori dal = 228 g × 1.45 = 331 kcal")
- Simulator check for UI changes: what was tapped, what was seen (screenshot path if available)
- Files changed; anything NOT verified (e.g. "needs real iPhone")
- Reviewer re-runs the commands; if numbers differ, the task is reopened.

## 6. Commands

```bash
swift build --build-tests          # package + tests
swift test                         # all Swift tests
python3 -I -m unittest discover -s tools/etl/tests
xcodegen generate                  # .xcodeproj is generated, never committed
```

- Simulator photo recognition: Apple's classifier can't run in the Simulator; Debug builds accept `CV_SIMULATED_LABELS="soup=0.76,curry=0.03"` (ADR-011).

## 7. Commit messages

- Imperative summary + bullet body + trailer naming the agent, e.g.
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` or `Co-Authored-By: DeepSeek Harness`
