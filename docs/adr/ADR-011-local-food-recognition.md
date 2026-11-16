# ADR-011 — Local food recognition: cascade + Apple's built-in classifier first

- **Status:** Accepted
- **Date:** 2026-11-15

## Decision

Introduce the recognition cascade (`CVRecognition`, PRD §11) with one stage today:
Apple Vision's built-in on-device image classifier (`ClassifyImageRequest`,
1,303 labels). Its food labels are mapped through an explicit allowlist
(`FoodLabelMap`) to **catalog searches**, and the results are shown as suggestions.
The user picks the food and the amount; calories still come only from the food
database through `NutritionCalculator` (a hypothesis is never a meal entry).

## Why this model first

- Free, offline, no download, no licence question, nothing leaves the device.
- Already on every supported iPhone; meets the PRD latency budget (< 2 s; measured
  in tests after warm-up).
- Food-specific models that know Indian dishes are rare and usually trained on
  research-only datasets (e.g. Food-101); adopting one needs a licence and an
  accuracy benchmark first (PRD §11.2 acceptance gate).

## How labels become foods

- A general classifier names food **types** (curry, naan, rice, pancake, soup,
  tortilla). For Indian meals the closest types are expanded into the dishes they
  usually are: curry → vegetable curry, chicken curry, dal, lentil curry, fish curry,
  chana saag, palak paneer; tortilla → roti, paratha; pancake → dosa; soup → dal,
  sambar; yogurt → dahi. One best catalog match per search, de-duplicated.
- Broad labels ("food", "fruit", "vegetable", "meat", "dessert", "drink") are
  reported as "looks like fruit" with no specific suggestion.
- Non-food labels (angelfish, dishwasher, teapot…) are never mapped. A test checks
  every mapped label exists in the classifier's vocabulary on the current OS.
- Strength shown as Likely (≥ 0.5) / Possible (≥ 0.2) / Maybe — coarse on purpose,
  because classifier scores are not calibrated probabilities.

## Cascade contract

`RecognitionStage { id, latencyBudget, recognize(input) }`. The coordinator runs
stages in order under each budget; failures, timeouts and cancellations are
recorded per stage (`StageOutcome`) and never block the manual path. When no stage
succeeded (`RecognitionReport.anyStageSucceeded == false`) the app says recognition
isn't working and offers search — it must never present that as "this isn't food".
Hypotheses
keep `stageID` + `modelVersion` (provenance). Equal labels merge, highest
confidence wins.

## Benchmark

`RecognitionBenchmark` (opt-in, `CV_BENCHMARK_DIR=<folder>`) runs labelled photos
named `<expected_label>__<name>.jpg` and prints top-1 / top-3 and p95 latency. A
frozen benchmark of real Indian meal photos (PRD §20 "Indian-food subset") still has
to be collected; until then no accuracy claims are made in the app.

Smoke check (2026-11-16, macOS, 4 Wikimedia Commons photos, not committed): the
expected type was in the top 3 for 4/4 (dal tadka → soup 0.76, chicken curry →
soup 0.41 / curry, butter naan → bread / naan, idli sambar → soup); p95 under 0.1 s.
Four photos say nothing about accuracy; they only show the pipeline works.

## Simulator limitation

`ClassifyImageRequest` (like `DetectBarcodesRequest`) can't run in the iOS Simulator
("Failed to create espresso context"). Debug simulator builds can replay labels via
`CV_SIMULATED_LABELS="soup=0.76,curry=0.03"` (`SimulatedRecognitionStage`, compiled
only for DEBUG + simulator) to test the UI. Real recognition must be checked on an iPhone.

## Next stages (planned)

- Personal memory / recent meals stage (PRD cascade step 2).
- A food-specific Core ML model behind the model registry once licensed and benchmarked.
- Apple Foundation Models image prompting as a capability-gated candidate generator.
- Portion size is not estimated here (Capability 6/7).
