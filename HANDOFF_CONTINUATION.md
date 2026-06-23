# Continuation Handoff — Bicycle Company Power BI Dashboard

**Date:** 2026-06-21
**Project:** `C:\Users\John Kent\OneDrive\Documents\Projects\portfolio-pbi\bicycle-company`
**Format:** PBIP with enhanced report format (**PBIR** — one `visual.json` per visual). Semantic model in **TMDL**.
**Not a git repo** — edits are saved directly to disk; nothing to commit.

The original task: review the previous agent's build (see `DASHBOARD_IMPLEMENTATION_HANDOFF.md`) and implement the remaining "needs Power BI Desktop" punch list. It turns out **most of those items can be done by editing the PBIR/TMDL files directly** — no Desktop required.

---

## ✅ COMPLETED THIS SESSION (all saved to disk, all JSON validated)

### 1. CRITICAL model bug fixed
`bicycles.SemanticModel/definition/tables/01 - Overview.tmdl` — 5 measures referenced a **non-existent `dim_date` table** (the real date table is `dimDate`). This silently broke **Profit YoY %, Coefficient of Variation, Monthly Profit Avg/StdDev, prior-year measures** → cascading to pages 3, 5, 6.
Fixed: `dim_date[date]` → `dimDate[Date]`, `dim_date[month]` → `dimDate[month]` in: `Net Profit Prior Year`, `Revenue Prior Year`, `Units Prior Year`, `Monthly Profit Avg`, `Monthly Profit StdDev`.

### 2. Number format strings added (~30 measures)
In `01 - Overview.tmdl` and `02 - Profit Contribution.tmdl`. Currency `\$#,##0;(\$#,##0)` for revenue/profit/cost; `0.0%;-0.0%;0.0%` for margins/rates/YoY; `#,##0` for units; `0.00` for CV; `\$#,##0.00` for ASP/cost price.
**Gotcha:** `fact_daily_sales[margin_percent]` is stored as a **0–100 number** (e.g. 48.4), so `Full Price Margin`, `Promo Margin`, `Margin Erosion` use literal-percent format `0.0"%"` (NOT the `%` multiplier format).

### 3. Sort-by columns
`bicycles.SemanticModel/definition/tables/dimDate.tmdl`:
- Added `day_of_week_num` column (`WEEKDAY([Date],2)`, Mon=1) to the calculated-table expression + column definition (hidden).
- `month_name` → `sortByColumn: month`
- `day_of_week` → `sortByColumn: day_of_week_num`
- Added explicit `sortDefinition` to 16 visuals (month/day axes Ascending; measure bars Descending). See sort code already applied.

### 4. Slicer sync across all 6 pages
- Added `syncGroup` to the 6 page-1 slicers (groupNames: `Year, Quarter, Category, Subcategory, Tier, Segment`).
- Shifted all existing visuals on pages 2–6 **down +20px** to clear the top band.
- Replicated all 6 slicers onto pages 2–6 (new 20-hex-char folder + `name`, same `syncGroup`).
- **Verified:** every page now has exactly 6 slicers.

---

## ⏳ REMAINING WORK

### TASK 5 — Conditional formatting (IN PROGRESS, nothing written yet)

**5a. Page 3 YoY cards — ALSO A BUG.** The 6 `cardVisual`s on page 3 are **identical** — none has a per-category filter, so they all show the same overall `Profit YoY %`. Each needs:
- a visual-level category filter (one of: `Road Bikes, Mountain Bikes, Gravel Bikes, Hybrid Bikes, Components, Accessories`),
- a title showing the category name (`visualContainerObjects.title`),
- green/red value color via `objects.calloutValue.color` bound to a **DAX color measure** (most reliable approach).

Page 3 card IDs left→right (x): `132cc2d6420fbc5f56e8`(40), `fd41983119039e9df93a`(349), `65fac417fdeaf70744df`(658), `a0b21f658a81679adc24`(967), `e885a037186941979250`(1276), `311acf015c6392bc54c4`(1585). (Note: y is now 40 after the +20 shift.)

**5b. CV table** (page 5 `tableEx` `b6f8bf22033b07b0510e`) and **scorecard** (page 6 `tableEx` `b799e916c714a35a2ecf`) — green/amber/red row backgrounds via `objects.values.backColorPrimary` bound to a color measure (no selector = applies to all columns = whole-row effect).

**5c. Profit Contribution % data bars / color scale** — page 2 matrix `pivotTable` `dd58b34d763e0b18fc92`, column `02 - Profit Contribution.Profit Contribution %`. Use a green color-scale background (`values.backColor` with `FillRule` gradient) keyed to the measure. (Gradient is lower-risk than true data bars.)

**5d. Heat map color scale** — page 4 matrix `pivotTable` `f9daa50c235b18b62cf8`, values `Avg Daily Profit`. White→blue gradient via `values.backColor` `FillRule` `linearGradient2`.

### TASK 6 — Reference lines, matrix expand, page titles
- **Median reference lines** on page 6 scatter `0f4a8769089f097ae1f5` (X=Net Profit, Y=Profit YoY %) and page 2 scatter `20016c27f3ca5d69e936` (X=Net Profit, Y=Overall Margin %). Cleanest path: create median DAX measures and bind constant-line `value` to them. **Object key uncertain for scatter** — was mid-research when paused; likely `y1AxisReferenceLine`/`x1AxisReferenceLine` (cartesian) but confirm against a real scatter example (`data-goblin/power-bi-agentic-development` repo has `scatterChart-flash.json` — the lookup that was interrupted).
- **Matrix expand-all default** — page 2 `pivotTable` `dd58b34d763e0b18fc92` (category→subcategory→tier). Needs row-hierarchy expansion state.
- **Page titles** — DECIDED TO SKIP on-canvas titles: the full-width slicer band (x40–1880, y2) leaves no clean top space; page tab display names already serve as titles. Reconsider only if you redesign the top band.

---

## VERIFIED PBIR STRUCTURES (researched this session — don't re-derive)

**Authoritative reference repo:** `lukasreese/powerbi-claude-skills` → `pbir-report-builder/references/` (formatting-objects.md, json-templates/, example/card-kpi-with-yoy.md). Fetch via `gh api`.

**Slicer sync** — inside `visual`:
```json
"syncGroup": { "groupName": "Year", "fieldChanges": true, "filterChanges": true }
```

**Sort** — inside `visual.query`:
```json
"sortDefinition": { "sort": [ { "field": { "Column"|"Measure": { "Expression": {"SourceRef":{"Entity":"..."}}, "Property":"..." } }, "direction": "Ascending"|"Descending" } ], "isDefaultSort": true }
```

**Visual-level filter** — at **container top level** (sibling of `visual`, NOT inside it). Real Power BI structure:
```json
"filterConfig": {
  "filters": [{
    "name": "<20hex>", "ordinal": 0,
    "field": { "Column": { "Expression": {"SourceRef":{"Entity":"dim_product"}}, "Property":"category" } },
    "type": "Categorical",
    "filter": {
      "Version": 2,
      "From": [{ "Name": "d", "Entity": "dim_product", "Type": 0 }],
      "Where": [{ "Condition": { "In": {
        "Expressions": [{ "Column": { "Expression": {"SourceRef":{"Source":"d"}}, "Property":"category" } }],
        "Values": [[{ "Literal": { "Value": "'Road Bikes'" } }]]
      }}}]
    }
  }]
}
```
NOTE: the existing page-3 cards have an **empty `filterConfig` in the WRONG place (inside `visual`)** — remove that and add the correct top-level one.

**Card conditional color** — inside `visual.objects` (bind to a measure that returns a hex string):
```json
"calloutValue": [{ "properties": { "color": { "solid": { "color": { "expr": {
  "Measure": { "Expression": {"SourceRef":{"Entity":"01 - Overview"}}, "Property":"YoY Color" } } } } } }]
```

**Container title** — at container top level:
```json
"visualContainerObjects": { "title": [{ "properties": {
  "show": {"expr":{"Literal":{"Value":"true"}}},
  "text": {"expr":{"Literal":{"Value":"'Road Bikes'"}}},
  "bold": {"expr":{"Literal":{"Value":"true"}}} } }] }
```

**Table cell background (tableEx)** — `visual.objects.values[].properties.backColorPrimary` (and `backColorSecondary` for alternating). Bind `.solid.color.expr` to a color measure, OR use a `Conditional`/`Cases` expr.

**Gradient color scale (matrix/heat map)** — `values.backColor.solid.color.expr`:
```json
"FillRule": {
  "Input": { "Measure": {"Expression":{"SourceRef":{"Entity":"01 - Overview"}},"Property":"Avg Daily Profit"} },
  "FillRule": { "linearGradient2": {
    "min": {"color":{"expr":{"Literal":{"Value":"'#FFFFFF'"}}}},
    "max": {"color":{"expr":{"Literal":{"Value":"'#2C7BB6'"}}}},
    "nullColoringStrategy": {"strategy":{"expr":{"Literal":{"Value":"'asZero'"}}}} } }
}
```

**Recommended color helper measures to add to `01 - Overview.tmdl`:**
```
YoY Color = IF([Profit YoY %] >= 0, "#107C10", "#D13438")
CV Color = SWITCH(TRUE(), [Coefficient of Variation] < 0.5, "#C6EFCE", [Coefficient of Variation] <= 1, "#FFEB9C", "#FFC7CE")
Scorecard Color = SWITCH(TRUE(), [Profit YoY %] < 0, "#FFC7CE", [Coefficient of Variation] > 1, "#FFEB9C", "#C6EFCE")
```
(give these `formatString` of text/none; they return hex strings)

---

## FULL VISUAL INVENTORY (page → visualType → id; positions are pre-shift, pages 2–6 now +20 in y)

**Page 1 Executive Summary `f0f907540000edd40929`** (content starts y=34, slicers y=2):
- cardVisual `999372f27dde9e05c218` (5 KPIs: Total Revenue, Net Profit, Overall Margin %, Total Units, Return Rate)
- clusteredColumnChart `1fdb90face751a4588a8` (category × year, Net Profit) — sorted
- donutChart `bf78c0302727663e2f02` (category, Net Profit) — sorted
- lineChart `12564044618806a948ea` (month_name × year, Net Profit) — sorted
- 6 slicers: `e1697df1…`(year) `de9daefc…`(quarter) `7416fb1f…`(category) `93c2cccd…`(subcategory) `7e8a4aab…`(tier) `65a2f264…`(segment)

**Page 2 Profit Contribution `d7c1098e6c5f8502e0cf`:**
- cardVisual `43e5607aa220c577be36` (Net Profit), `47b9c8d29292a84559b2` (Overall Margin %), `ebb7e9b51a4d645bc226` (Profit Contribution %)
- pivotTable `dd58b34d763e0b18fc92` (matrix: category→subcategory→tier; Units, ASP, Avg Cost, Net Profit, Margin %, Profit Contribution %) ← **data bars + expand-all**
- hundredPercentStackedBarChart `ebe1f04f0fc2401d50f2` (month_name × category) — sorted
- waterfallChart `bb314d9e404221e4d6f9` (category, Net Profit) — sorted
- scatterChart `20016c27f3ca5d69e936` (X Net Profit, Y Overall Margin %, size Units, detail subcategory) ← **median ref lines**

**Page 3 Trend & Growth `p3trendgrowth00000001`:**
- 6 cardVisuals (all `Profit YoY %`, see 5a) — `132cc2d6…` `fd419831…` `65fac417…` `a0b21f65…` `e885a037…` `311acf01…`
- lineChart `262ababe36b693b581be` (36-month by category) — sorted
- clusteredBarChart `8af9ca63dbdf36579d49` (subcategory, Profit YoY %) — sorted ← could add green/red bar colors
- lineChart `40cc29bec505da84ad57` (tier trends, small multiples by category) — sorted

**Page 4 Seasonality & Velocity `p4seasonvelocity000001`:**
- pivotTable `f9daa50c235b18b62cf8` (month_name rows × category cols, Avg Daily Profit) ← **heat map gradient** — sorted
- barChart `21a60fc588b450560163` (subcategory, Avg Daily Units) — sorted
- lineChart `5a05379ad504bd6f75b4` (day_of_week × category, Avg Daily Profit) — sorted (weekday order now works)
- clusteredColumnChart `432eb41e570dba4b2117` (month_name, Full Price vs Promo Margin) — sorted

**Page 5 Profit Stability `p5stability0000000001`:**
- cardVisual `88cde76193bcb2bfa2cd` (CV), `1defdf080fa813ff4709` (CV), `fd9c24f8dcc5428a41cc` (Return Profit Loss)
- clusteredColumnChart `2916ea076f5311d7f3b0` (category, Net Profit) — sorted
- tableEx `b6f8bf22033b07b0510e` (subcategory, Monthly Avg/StdDev/CV) ← **CV row colors** — sorted by CV asc
- stackedBarChart `23a554dfdb39bb5b1fe1` (tier × category, Return Profit Loss)
- scatterChart `a1d7e845039a11e8364d` (X Monthly Profit Avg, Y CV, detail subcategory)

**Page 6 Decision Support `p6decisionsupport00001`:**
- scatterChart `0f4a8769089f097ae1f5` (X Net Profit, Y Profit YoY %, size Avg Daily Units) ← **median ref lines (BCG quadrants)**
- 4 textboxes (EXPAND/HOLD/REVIEW/SUNSET): `26cd…` `e015…` `57b9…` `6571…`
- tableEx `b799e916c714a35a2ecf` (scorecard) ← **row colors** — sorted by Net Profit desc

**Page 7 `5b1ea905878c869857cf` "Dynamic Highlighted Trendline"** — orphan demo page (1280×720), not part of the 6-page spec. Harmless; left as-is. Consider removing for a cleaner portfolio.

---

## DATA FACTS
- Categories: Accessories, Components, Gravel Bikes (Endurance/Race Gravel), Hybrid Bikes (Bikepacking/Commuter), Mountain Bikes (Downhill/Enduro/Hardtail), Road Bikes (Endurance/Race Road).
- Tiers: Upper, Mid, Lower, **NA** (Accessories/Components have tier="NA").
- Date range 2023-01-01 → 2025-12-31 (3 years). `margin_percent` is 0–100 scale.
- Relationships: fact→dim_product (product_id), fact→dim_customer_segment (segment_id), fact→dim_promotion (promo_id), fact→dimDate (date→Date). `dimDate` is the marked date table.

## HOW TO VALIDATE
No Desktop available in CLI. After edits, validate JSON parses:
```
python -c "import json,glob; [json.load(open(f,encoding='utf-8')) for f in glob.glob('bicycles.Report/definition/**/*.json',recursive=True)]; print('OK')"
```
PBIR is tolerant: a malformed formatting *object* is usually ignored rather than breaking report load, but a malformed required field (query/filter) can break a visual. Keep formatting additive.

## TASK LIST STATE (TaskCreate/TaskUpdate)
#1 dim_date fix ✅ · #2 sort-by ✅ · #3 formats ✅ · #4 slicer sync ✅ · #5 conditional formatting ⏳ (in_progress) · #6 ref lines + expand + titles ⏳ (pending)
