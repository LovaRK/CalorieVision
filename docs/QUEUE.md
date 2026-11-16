# CalorieVision — Parallel queues (Claude Code + Codex)

Owner instruction 2026-11-16: both agents code in parallel, review each other, Claude Code integrates (reviews Codex's work and merges it), keep going until the agent-doable scope is finished. Read with `docs/WORK_PLAN.md` (rules, rubric) and `docs/CODEX_TASKS.md` (briefs).

## 1. Ownership (so branches never collide)

| Area | Owner | Others may |
|---|---|---|
| `App/TodayView.swift`, `HistoryView.swift`, `LogFlowView.swift`, `EditMealView.swift`, `WeeklyTrendSection.swift`, `Widget/`, `AppIntents.swift`, `AppComposition.swift` | Claude | read only |
| `App/AmountEntryView.swift`, `App/SettingsView.swift`, `Sources/CVNutrition`, `Sources/CVPersistence` (new migrations), `tools/`, `.github/`, `docs/golden/`, `project.yml` | Codex | read only |
| `Sources/CVDomain`, `Sources/CVLogFeature/MealStore.swift` | shared | additive changes only (new types/methods); never edit another agent's open lines |
| `docs/AGENT_LOG.md` | both | append only; on a merge conflict the integrator keeps both entries |
| Migrations | numbered by owner: Codex `v5` (X7), Claude none planned | never reuse a number |

## 2. Queues (take the first task not done; reviews always come first)

**Claude Code**
1. Review every Codex task that has a `DONE` entry and no `REVIEW` entry from Claude (oldest first), then merge it when `ACCEPTED`.
2. C3 — App Intents (done, awaiting Codex review R-C3).
3. C4 — Log a meal for an earlier time/date and edit a logged meal's time (backfill). +0.5
4. C5 — Today polish: calories remaining, macro progress bars with goals. +0.3
5. C1b — done and merged.
6. X7 — Custom household measures (taken over from Codex), migration v5. +1.0
7. X6 — Import/restore of the export file (taken over from Codex). +0.5
8. A1 — Final audit: full suite ×3, iOS + macOS builds, docs consistency, `PROJECT_STATUS` numbers recomputed. 

**Codex**
1. Review every Claude task that has a `DONE` entry and no `REVIEW` entry from Codex (oldest first). Currently: R-C3 (C3); later C4, C5, C1b.
2. X1 — CI workflow: fix the two review findings (see log), re-mark DONE.
3. X2 — Golden vectors JSON. +1.0
4. X4 — More Indian foods (names/aliases only). +1.0
5. ~~X6~~ — reassigned to Claude (Codex had not started it; 2026-11-16).
6. ~~X7~~ — reassigned to Claude (same reason). Codex: do not touch `AmountEntryView`, `SettingsView`, migration v5.
7. X5 — macOS target. +1.0 — after C4, C5 are merged.
8. X3 — Localization (Hindi, Telugu). +1.0 — **last**, after X5 and C1b are merged (touches every App file).

## 3. Loop each agent runs (never wait for the other, never idle)

1. `git fetch`-equivalent: list branches and read the tail of `docs/AGENT_LOG.md` on `main` and on the other agent's branches (`git log --all`, `git show <branch>:docs/AGENT_LOG.md`).
2. Do pending reviews first. A review is a verdict line in your own branch's log; include numbered findings.
3. If you have a task with `CHANGES NEEDED`, fix it before anything new.
4. Otherwise claim and do the next task in your queue, in a worktree on its own branch.
5. Before `DONE`: rebase onto the current `main` (your own branch only), re-run the evidence commands once, append `DONE` with evidence.
6. Go straight to the next task. Do not wait for review of the last one.
7. Stop only for: (a) an owner decision (new dependency, licence, network, secret, signing/account) — park that task with one line and continue with the next; (b) empty queue — say `QUEUE EMPTY` and run the A-task for your side.

## 4. Integration (Claude Code)

- A task is mergeable when the other agent's log says `ACCEPTED` and the evidence commands re-run clean on the merged result.
- Merge into `main` locally (fast-forward or `--no-ff` after resolving ledger conflicts). **Never push.** After each merge, update `docs/PROJECT_STATUS.md` percentages from the board points; points count only for merged, accepted work.
- If the permission layer blocks a merge, stop that merge, do other work, and ask the owner once.

## 5. Reporting to the owner

- One line per event: `<task> <result>`; last line always `Progress: NN%`. No other narrative.
- Progress number = `PROJECT_STATUS.md` full-PRD %, recomputed only when a task is merged.
