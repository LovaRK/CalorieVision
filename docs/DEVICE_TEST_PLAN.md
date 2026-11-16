# CalorieVision — Real-iPhone test plan

- **Purpose:** close the "device-only checks" in `docs/PROJECT_STATUS.md` §8 and verify Health and the widget on hardware. The Simulator cannot run the Vision classifier or barcode detector.
- **Who runs it:** the owner, with a real iPhone. An agent can prepare the build and read the evidence, but cannot hold the phone.
- **Result goes to:** `docs/AGENT_LOG.md` as one `DEVICE TEST` entry (format in §9), plus a copy of the filled table (§8).
- **Rule:** no accuracy claim goes into the app or docs unless it comes from the frozen set in §5.

## 1. Before you start (one-time)

- [ ] iPhone on iOS 18 or later, passcode set, Developer Mode on (Settings › Privacy & Security › Developer Mode).
- [ ] Mac with Xcode, iPhone connected by cable (or paired wirelessly).
- [ ] **Signing (owner decision):** pick a Team in Xcode for both targets, `CalorieVision` and `CalorieVisionWidget`.
  - Both need the App Group `group.com.plovark.calorievision`; the app also needs the HealthKit capability.
  - Xcode registers these on your Apple account when you choose "Automatically manage signing". That is an account change, so it is yours to approve.
  - Some capabilities may be limited on a free personal team. If Xcode refuses one, note which, and stop: do not remove the entitlement to get past it.
- [ ] Keep the signing change local: do not commit your Team ID. `project.yml` stays ad-hoc (`-`).
- [ ] Build and run: `xcodegen generate`, open `CalorieVision.xcodeproj`, choose your iPhone, Run.
- [ ] Note the app version and commit: `git rev-parse --short HEAD` → write it in the log entry.

## 2. Test data to prepare

- [ ] **Packaged foods (5):** at least 2 with a barcode and nutrition table in English, 1 with kJ only, 1 with a "per serve + per 100 g" table, 1 with no table.
- [ ] **Meals for recognition (30 minimum):** real plates you can photograph. Cover the cases the app cares about: dal and rice, roti, idli/dosa, curry, biryani, salad, fruit, a plate with several foods, and 3 non-food photos (empty plate, table, hand).
- [ ] Name the files `<expected_label>__<n>.jpg`, for example `soup__01.jpg`. Labels are Apple classifier terms (see ADR-011), not dish names; keep a second column in your notes with the real dish.
- [ ] Freeze the set: copy the folder, do not add or swap photos after the first run (otherwise the score is meaningless).

## 3. Offline and privacy (do first, 5 minutes)

- [ ] Turn on Airplane mode. Open the app: Today, History, food search all work.
- [ ] Log a meal by search and by amount. Close and reopen: the meal is still there.
- [ ] Take a food photo and a label photo in Airplane mode: both are processed (nothing says "no connection").
- [ ] Settings › Privacy & Security › Camera: CalorieVision is listed; the permission text matches the app (reads barcodes and labels, suggests foods; photos stay on the phone).
- [ ] Expected: no feature needs the network. Any network error text is a failure.

## 4. Barcode and nutrition label (ADR-010)

For each packaged food from §2:

- [ ] Scan barcode from the camera: the barcode is detected within a few seconds in normal room light.
- [ ] Unknown barcode → the review screen opens pre-filled from the table; empty fields are highlighted, not guessed.
- [ ] Compare every value with the printed label. Record each wrong or missing value.
- [ ] kJ-only label: the value is converted and flagged on the review screen.
- [ ] "Per serve + per 100 g" label: the per 100 g column is used.
- [ ] Save, then log it: calories match the label for the chosen amount.
- [ ] Scan the same barcode again: it opens the saved food directly (works in Airplane mode).
- [ ] Label with no table: the app says it is not a nutrition table and offers manual entry.
- [ ] Hard cases: glare, curved pack, small text, dim light, upside-down. Record which fail.
- [ ] Pass bar for "device verified": 5 of 5 packs end with correct calories after you fix at most the fields the app highlighted; no silent wrong value.

## 5. Photo recognition (ADR-011)

- [ ] Take each §2 meal photo with the in-app camera (not the library) at least once; use the library for the rest.
- [ ] For each photo, record: top-3 suggested foods, whether the right food is among them, whether the app wrongly said "not food", seconds until suggestions appear.
- [ ] Run the frozen photos through the benchmark on the Mac for a second view:
  ```bash
  CV_BENCHMARK_DIR=<folder with the frozen photos> swift test --filter RecognitionBenchmark
  ```
  The Mac result and the phone result can differ; report both, and trust the phone.
- [ ] Non-food photos must never produce a confident food suggestion.
- [ ] Every suggestion needs you to pick a food and enter an amount; no calories appear without that.
- [ ] Pick the right food for 3 photos, then photograph a similar plate: the earlier choice is boosted (ADR-012).
- [ ] Expected today: the model is generic, so many Indian dishes land on labels like "soup" or "curry". Record the numbers, do not tune them away.
- [ ] Decision gate (written in the log, not in the app): if top-3 is below 70% on the Indian-food photos, the next job is a food-specific model, not more UI.

## 6. Camera and library flows

- [ ] First launch asks for camera permission once; denying it leaves a clear message and the library path still works.
- [ ] Rotate the phone and shoot in portrait and landscape: the photo is read upright (barcode and label still recognised).
- [ ] Cancel from the camera at every step: nothing is saved.
- [ ] Interrupt with a call or app switch mid-scan: the app returns to a sane screen.

## 7. Apple Health and widget (ADR-016)

**Health** (device Health app: Browse › Nutrition):
- [ ] Turn on "Save meals to Apple Health": the system sheet lists 5 types, write only. Allow all.
- [ ] Log a meal: within a few seconds Dietary Energy, Protein, Carbs, Fat, Fiber show it in Health, with the same values.
- [ ] **Edit** the meal's amount: Health shows one entry with the new values (no duplicate). This is the untested path.
- [ ] Delete the meal: the entries are gone from Health.
- [ ] Turn the toggle off, log a meal: nothing new reaches Health. Entries already there stay.
- [ ] Deny one type in Health › Sources: the app does not crash; note what it shows.
- [ ] Meals logged before you turned sync on are not copied.

**Widget:**
- [ ] Long-press the Home Screen › + › CalorieVision: both small and medium widgets are offered.
- [ ] Add both. They show today's kcal, goal progress and the last-7-days bars; unlogged days show a thin line.
- [ ] Log a meal: the widget updates within a minute or so.
- [ ] Change the goal: the widget updates.
- [ ] Leave the phone overnight (or change the date): the widget must not show yesterday as today; it asks you to open the app.
- [ ] Tap the widget: the app opens.
- [ ] Light and dark mode, and largest text size: nothing clipped.
- [ ] Airplane mode: unchanged.

## 8. Results table (copy into the log)

| # | Area | Result | Evidence (photo, screenshot, numbers) | Notes |
|---|---|---|---|---|
| 3 | Offline + privacy | pass / fail | | |
| 4 | Barcode + label | pass / fail | n of 5 packs | |
| 5 | Photo recognition | numbers | top-1 %, top-3 %, median seconds | |
| 6 | Camera flows | pass / fail | | |
| 7a | Health write / edit / delete | pass / fail | | |
| 7b | Widget | pass / fail | | |

## 9. What to send back

- The filled table (§8).
- Screenshots: one per failure, plus the Health entries after write and after edit, plus both widgets.
- For recognition: the per-photo list (file, real dish, top-3, hit or miss, seconds).
- Any crash: Settings › Privacy & Security › Analytics & Improvements › Analytics Data → the `CalorieVision` entry, or the Xcode Organizer crash report.
- Log entry format in `docs/AGENT_LOG.md`:
  ```
  ### <date time> · DEVICE TEST · <who>
  - Build: <commit>, iPhone <model>, iOS <version>, signed with <personal/paid team>
  - Results: <table>
  - Failures: <list with evidence>
  - Verdict: pass / pass with fixes / blocked
  ```

## 10. After the test

- Update `docs/PROJECT_STATUS.md`: remove each verified item from §8 and adjust the capability percentages (3, 4, 8) by evidence, not by feel.
- Each failure becomes a task in the log with the evidence attached.
- Do not claim recognition accuracy anywhere until §5 has a frozen-set number.
