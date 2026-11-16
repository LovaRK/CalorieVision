# ADR-013 — Portion size v1: household measures, half pieces, portion memory

- **Status:** Accepted
- **Date:** 2026-11-16

## Decision

Portion v1 helps the user state an amount accurately; it does **not** estimate portions
from photos. Every gram value comes from USDA data or plain arithmetic on it.

1. **Household measures from the food's own cup weight.** For every reference food with
   a USDA "1 cup" serving (5,778 foods, e.g. Dal 1 cup = 240 g; rice "1 cup, cooked" =
   163 g), add:

   | Measure | Volume | Dal | Cooked rice |
   |---|---|---|---|
   | 1 katori | 150 ml | 152 g | 103 g |
   | ½ cup | 118.3 ml | 120 g | 82 g |
   | 1 tablespoon | 15 ml | 15 g | 10 g |

   `grams = cup grams × ml ÷ 236.5882365` (one US cup, the FNDDS cup), rounded to whole
   grams half-up, computed in `Decimal`. The **katori size (150 ml) is the only
   convention**; it is in the serving name and explained on screen ("use grams if your
   bowl is a different size").
   - Not added when the food already has that measure (e.g. a USDA "1 tbsp"), when the
     food has no whole-cup serving ("1/2 cup", "1 cupcake" don't count), or when the
     exact weight is under 1 g (rounding would distort it).
   - Applied in `CombinedFoodRepository` to reference foods only. Foods created from a
     packet label keep exactly the servings printed on the label.
   - Serving IDs (`hm:katori-150ml`, `hm:half-cup`, `hm:tbsp-15ml`) encode the volume; if
     a volume ever changes it gets a new ID, so saved meals keep their meaning.

2. **Half pieces.** Serving counts step by ½ (½ dosa, 1½ roti, 1½ katori); shown as
   "1½", never as a rounded "2". The calculator already accepted any positive Decimal.

3. **Live preview.** The amount screen shows grams and kcal for the current choice
   before Continue (same `NutritionCalculator`).

4. **Portion memory.** A food opens with the amount used the last time it was logged
   (from history, no new storage), marked "Same amount as last time" until changed.
   Ignored if that serving no longer exists for the food. Foods with servings open in
   Servings mode; others in grams.

## Not in this step (Portion R&D, needs a real iPhone and measured data)

- Counting pieces in a photo (3 idli), plate/bowl size from the image, depth/LiDAR
  volume, multi-view. These need a measured ground-truth set (kitchen scale + photos)
  before any claim of accuracy (PRD portion risk).
- Regional katori sizes or a user-set bowl size (a later setting could add a second
  versioned measure ID).
