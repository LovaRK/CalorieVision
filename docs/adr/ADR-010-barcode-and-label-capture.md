# ADR-010 — Barcode and nutrition-label capture (Capability 3)

- **Status:** Accepted
- **Date:** 2026-11-15

## Decision

Packaged foods are captured from a **photo** (camera or photo library) and read
**on-device** with Apple Vision: barcodes (`DetectBarcodesRequest`: EAN-13, EAN-8,
UPC-E, ITF-14) and text (`RecognizeTextRequest`, accurate, no language correction).
A deterministic parser turns the text into a nutrition label; the **user confirms
every value** before a food is created. Saved label foods and barcode links live in
the user's own database, so the next scan of the same barcode resolves offline.

There is **no bundled barcode/product database yet** (see Deferred).

## Flow

1. Scan photo → barcodes + text rows (`CVCapture.VisionImageScanner`).
2. Known barcode (linked earlier) → open that food directly.
3. Otherwise, if a nutrition table was read → review screen pre-filled; fields the
   parser could not read are empty and highlighted. Nothing is guessed.
4. User enters a name, checks the numbers, saves → `user:<uuid>` food (+ barcode
   link) → log it like any other food.
5. Nothing readable → explain, offer manual entry or another photo.

## Parser rules (`NutritionLabelParser`, pure Swift, unit-tested)

- Rebuilds table rows from OCR cells by vertical alignment (`TextLayout`).
- Column choice: "per 100 g" header → that column; "per serve … per 100 g" →
  second column; no per-100 g header → per serving (US Nutrition Facts).
- Energy: kcal-tagged numbers first, then "Energy (kcal)" rows, then US "Calories";
  kJ-only labels are converted (÷ 4.184, rounded) and flagged on the review screen.
- Fat excludes saturated/trans/mono/poly; % daily values are ignored; mg → g.
- Numbers: decimal comma "7,2" → 7.2, "2,100" → 2100; fractions like "2/3" are not
  numbers; common OCR slips fixed ("O.5" → 0.5, "kcaI" → kcal).
- A second column with only one number on the row is **not guessed** (left empty).
- Fewer than two core values → "not a nutrition table".

## Storage

User database migration **"v2"** (append-only; "v1" untouched):
`user_food(id, name, food_json, created_at)` and
`barcode_link(gtin PRIMARY KEY, food_id, created_at)`. Barcodes are stored as
GTIN-14 with a validated GS1 check digit, so UPC-A and EAN-13 forms of one code match.
Per-serving labels are stored per 100 g (`value × 100 / serving g`, rounded half-up
to 2 dp) with the label serving kept as a serving, so logging one serving
reproduces the label's own numbers. Provenance: `user-label:<ms>[:gtin:<gtin14>]`.
User foods never modify USDA reference records (`CombinedFoodRepository`).

## Privacy

Photos are processed on the device and not stored. The photo picker gives the app
only the selected photo. Camera use is explained in `NSCameraUsageDescription`.

## Known limits

- **iOS Simulator:** Vision's barcode detector is unavailable ("Failed to create
  barcode detector"). The scan continues with text only and the review screen says
  barcodes couldn't be checked. Barcode scanning must be verified on a real iPhone.
  (`swift test` on macOS does exercise real barcode + OCR on generated images.)
- Labels photographed at an angle, curved packets or glare can lose cells; those
  values come back empty for the user to type.
- No live camera viewfinder yet (photo capture only).

## Deferred

- **Product database for first-time barcodes.** USDA Branded Foods is mostly US
  products; Open Food Facts covers more Indian products but is ODbL (share-alike,
  attribution) and needs a licence decision before bundling.
- Live scanning with VisionKit `DataScannerViewController` (device-only).
