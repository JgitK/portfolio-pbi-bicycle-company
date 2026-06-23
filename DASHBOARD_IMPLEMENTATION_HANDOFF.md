# Power BI Dashboard Implementation Handoff
## Bike Retailer Profitability Dashboard - Visual Build

This document is for implementing the 6 dashboard pages with all visuals, formatting, and interactions.

---

## Overview

- **Data Model**: Fully built with 30+ DAX measures in folders
- **Available Measures Table**: "01 - Overview" (all measures organized in display folders)
- **Available Dimensions**: dim_product, dim_date, dim_customer_segment, dim_promotion
- **Date Table**: dimDate (marked as official date table)
- **Key Insight**: Dashboard proves that absolute profit dollars matter more than margin percentage

---

## Global Slicer Setup (Apply to ALL Pages)

Create synchronized slicers at the top of each page. These must be synced across all 6 pages.

| Slicer | Field | Type | Position |
|--------|-------|------|----------|
| Year Slicer | dimDate[year] | Dropdown | Top-left |
| Quarter Slicer | dimDate[quarter] | Dropdown | Top-left, below Year |
| Category Slicer | dim_product[category] | Dropdown | Top-center-left |
| Subcategory Slicer | dim_product[subcategory] | Dropdown | Top-center |
| Tier Slicer | dim_product[tier] | Dropdown | Top-center-right |
| Segment Slicer | dim_customer_segment[segment_name] | Dropdown | Top-right |

**Sync behavior**: All slicers must sync across all 6 pages and be available for filtering.

---

## Page 1: Executive Summary
**Purpose**: Business health at a glance. Director should understand the shape in 5 seconds.

### Layout
- Row 1: 5 KPI cards
- Row 2: 3 visuals (profit by category, profit share, monthly trend)

### Visuals

| # | Name | Type | Fields | Formatting | Notes |
|---|------|------|--------|-----------|-------|
| 1 | Total Revenue | Card | Measure: [Total Revenue] | Currency, no decimals ($1,234,567) | Position: Top-left |
| 2 | Net Profit | Card | Measure: [Net Profit] | Currency, no decimals | Position: Top-center-left |
| 3 | Overall Margin % | Card | Measure: [Overall Margin %] | Percentage, 1 decimal (46.2%) | Position: Top-center |
| 4 | Total Units | Card | Measure: [Total Units] | Thousands separator, no decimals (182,304) | Position: Top-center-right |
| 5 | Return Rate | Card | Measure: [Return Rate] | Percentage, 1 decimal (2.1%) | Position: Top-right |
| 6 | Profit by Category | Clustered Bar Chart | Axis: dim_product[category], Values: [Net Profit], Legend: dimDate[year] | Sort descending by Net Profit. Show 3 years of bars side-by-side per category | "Where does the money come from" chart |
| 7 | Profit Share | Donut Chart | Legend: dim_product[category], Values: [Net Profit] | Show proportion of total profit. Add data labels with category name and % | Visual emphasis on profit distribution |
| 8 | Monthly Trend | Line Chart | X-axis: dimDate[date] (aggregated to Month), Values: [Net Profit], Legend: dimDate[year] | 3 lines, one per year. Show trajectory across full 3-year span | Overall business trajectory |

### Formatting Standards
- Cards: Large font (18pt), centered
- Charts: Use Power BI default color palette, ensure legend is visible
- Grid layout: Responsive, maintain spacing

---

## Page 2: Profit Contribution (Core Thesis Page)
**Purpose**: Prove absolute profit dollars > margin percentage. Central argument of dashboard.

### Layout
- Row 1: 3 KPI cards (highest profit category, highest margin category, top 2 combined %)
- Row 2: Large matrix (centrepiece visual) + waterfall + scatter
- Row 3: Monthly profit share + profit waterfall detail

### Visuals

| # | Name | Type | Fields | Formatting | Notes |
|---|------|------|--------|-----------|-------|
| 1 | Highest Profit Category | Card | Text box or TOPN() result. Manually set to category with highest Net Profit | Large bold text | e.g., "Accessories" |
| 2 | Highest Margin Category | Card | Text box. Manually set to category with best Overall Margin % | Large bold text | e.g., "Road Bikes" |
| 3 | Top 2 Categories Combined % | Card | Measure: Calculate top 2 categories' [Net Profit] sum ÷ total | Percentage, 1 decimal | Should be ~60-70% |
| 4 | Profit Anatomy Matrix | Matrix Table | Rows: dim_product[category] → dim_product[subcategory] → dim_product[tier] (drill hierarchy). Values: [Total Units], [Avg Selling Price], [Avg Cost Price], [Net Profit], [Overall Margin %], [Profit Contribution %] | Sort by [Net Profit] descending. Enable drill-down. Add data bars (conditional formatting) on [Profit Contribution %] column (green scale, 0-100%). Expand all rows by default | **CENTREPIECE VISUAL** — exposes the thesis. Shows why mid-tier dominates absolute profit. |
| 5 | Monthly Profit Share | 100% Stacked Bar Chart | X-axis: dimDate[month_name], Values: [Net Profit], Legend: dim_product[category] | Stack to 100%. Show which categories own each month's profit. Sort X-axis by month number (1-12), not alphabetically | Seasonality insight |
| 6 | Profit Waterfall | Waterfall Chart | Category: dim_product[category], Values: [Net Profit] | Show how each category builds to total. Sort by [Net Profit] descending | Visual buildup of profit |
| 7 | Margin vs Profit Scatter | Scatter Chart | X-axis: [Net Profit], Y-axis: [Overall Margin %], Size: [Total Units], Details: dim_product[subcategory] | Bubble size = units. Tooltip shows subcategory, units, profit, margin. Highlight "trap": high-margin/low-profit (upper-left) vs low-margin/high-profit (lower-right) | **THE TRAP EXPOSED** — visually proves the thesis |

### Formatting Standards
- Matrix: Large font, bold headers, alternating row colors
- Waterfall: Use profit color (green) for positive, red for negative
- Scatter: Add reference lines at median X and median Y (optional but helpful)

---

## Page 3: Trend & Growth
**Purpose**: Show which product lines are growing, shrinking, or flat. Separate structural trends from noise.

### Layout
- Row 1: 6 YoY percentage cards (one per category)
- Row 2: 36-month trend line chart
- Row 3: YoY by subcategory bar chart + tier trends (small multiples)

### Visuals

| # | Name | Type | Fields | Formatting | Notes |
|---|------|------|--------|-----------|-------|
| 1-6 | YoY % Cards (1 per category) | Card | Measure: [Profit YoY %] filtered to each category (Road Bikes, Mountain Bikes, Gravel Bikes, Hybrid Bikes, Components, Accessories) | Percentage, 1 decimal. **Conditional formatting: Green if positive, Red if negative**. Large font | 6 cards in a row. Accessories ~+15%, Gravel ~-3%, Hybrid ~+12% |
| 7 | 36-Month Trend | Line Chart | X-axis: dimDate[date] (aggregated to Month), Values: [Net Profit], Legend: dim_product[category] | 6 lines, one per category. Full 3-year view (36 months). Show clear diverging trajectories | Diverging trajectories tell growth story |
| 8 | YoY by Subcategory | Clustered Bar Chart | Axis: dim_product[subcategory], Values: [Profit YoY %] | Sort by [Profit YoY %] descending. **Conditional formatting: Green (positive) / Red (negative)** bars. Show which models drive growth | Drill into subcategory winners/losers |
| 9 | Tier Trends (Small Multiples) | Line Chart (with small multiples field) | X-axis: dimDate[date] (Month grain), Values: [Net Profit], Legend: dim_product[tier], Small Multiple: dim_product[category] | One mini chart per category (6 total). Each shows 3 tier lines (Upper/Mid/Lower). Reveals whether growth comes from premium or volume | Only meaningful for bike categories; parts/accessories stay flat |

### Formatting Standards
- YoY Cards: Conditional formatting (green/red) must be **very visible**
- Trend line: Ensure colors are distinct and legend is clear
- Small multiples: Equal-sized charts, consistent Y-axis scaling for comparability

---

## Page 4: Seasonality & Velocity
**Purpose**: Operational intelligence — when to stock, when to promote, which products move fastest.

### Layout
- Row 1: Seasonal heat map (wide)
- Row 2: Velocity bar chart (left) + Day-of-week pattern line (right)
- Row 3: Promo margin erosion chart

### Visuals

| # | Name | Type | Fields | Formatting | Notes |
|---|------|------|--------|-----------|-------|
| 1 | Seasonal Heat Map | Matrix with Conditional Formatting | Rows: dimDate[month_name], Columns: dim_product[category], Values: [Avg Daily Profit] | Sort rows by month number (1-12). **Conditional formatting: Color scale (white→light blue→dark blue for high profit)**. June/July glow hot for bikes; accessories stay moderate year-round | Heat map reveals seasonal patterns |
| 2 | Velocity Bar | Bar Chart | Axis: dim_product[subcategory], Values: [Avg Daily Units] | Sort descending by [Avg Daily Units]. Accessories ~55/day at top; bikepacking ~1-2/day at bottom | Which products move fastest |
| 3 | Day-of-Week Pattern | Line Chart | X-axis: dimDate[day_of_week], Values: [Avg Daily Profit], Legend: dim_product[category] | **CRITICAL**: Sort X-axis by weekday order (Monday, Tuesday, ... Sunday), NOT alphabetically. Saturday spike (~30% above avg), Monday trough (~30% below). 6 lines per category | Informs staffing & promo timing |
| 4 | Promo Margin Erosion | Clustered Bar Chart | X-axis: dimDate[month_name], Values: [Full Price Margin] and [Promo Margin] (two bars side-by-side per month) | Sort X-axis by month number. Gap between bars = margin erosion. Promos concentrate Oct-Dec. Label gap size | Shows promo cost |

### Formatting Standards
- Heat map: Clean, easy to scan (no gridlines). Color scale must be intuitive
- Velocity bar: Sort descending for clarity
- Day-of-week: MUST sort by actual weekday, not alphabetically (this is critical for the story)
- Promo chart: Show gap clearly; consider adding data labels for margin values

---

## Page 5: Profit Stability (Risk Assessment)
**Purpose**: Volatility matters — consistent $40K/month may be worth more than volatile $50K/month.

### Layout
- Row 1: 3 KPI cards (most stable, most volatile, return loss)
- Row 2: Profit range chart (min/max monthly) + CV table
- Row 3: Return cost by tier + stability vs size scatter

### Visuals

| # | Name | Type | Fields | Formatting | Notes |
|---|------|------|--------|-----------|-------|
| 1 | Most Stable Category | Card | Lowest [Coefficient of Variation] category. Manually set text | Large bold text | e.g., "Accessories" or category name |
| 2 | Most Volatile Category | Card | Highest [Coefficient of Variation] category. Manually set text | Large bold text | e.g., "Gravel Bikes" |
| 3 | Return Profit Loss | Card | Measure: [Return Profit Loss] | Currency, no decimals | Total profit lost to returns (negative dollar amount) |
| 4 | Profit Range Chart | Clustered Bar Chart (showing min/max) or Bullet Chart | Category: dim_product[category], Values: min and max monthly [Net Profit] | Wide bars = volatile, narrow = stable. Consider using error bars or bullet chart for clarity | Visual representation of volatility |
| 5 | CV Table | Table | Columns: dim_product[subcategory], [Monthly Profit Avg], [Monthly Profit StdDev], [Coefficient of Variation] | Sort by [Coefficient of Variation] ascending (most stable first). **Conditional format entire rows**: Green (low CV <0.5), Amber (medium 0.5-1.0), Red (high >1.0). Show 1 decimal for CV | Stability scorecard |
| 6 | Return Cost by Tier | Stacked Bar Chart | Axis: dim_product[tier], Values: [Return Profit Loss], Legend: dim_product[category] | Stack by category. Shows how returns erode profit by tier. Lower tier at ~7% return rate compounds thin margins hardest | Impact analysis |
| 7 | Stability vs Size Scatter | Scatter Chart | X-axis: [Monthly Profit Avg], Y-axis: [Coefficient of Variation], Details: dim_product[subcategory] | Bubble color by subcategory. Ideal = bottom-right (big profit, low volatility). Tooltip shows subcategory name | Risk-return plot |

### Formatting Standards
- KPI cards: Large, bold text
- CV table: Conditional formatting (green/amber/red) must be **very visible**. Make rows printable (bold headers)
- Range chart: Ensure min/max values are visible and labeled
- Scatter: Add optional reference lines at median X and median Y to show quadrants

---

## Page 6: Product Mix Decision Support (Recommendations)
**Purpose**: Synthesize everything into actionable recommendations. This is what a director reads to make decisions.

### Layout
- Row 1: Large portfolio scatter (centrepiece)
- Row 2: 4 recommendation text cards + decision scorecard table

### Visuals

| # | Name | Type | Fields | Formatting | Notes |
|---|------|------|--------|-----------|-------|
| 1 | Portfolio Scatter (BCG Matrix) | Scatter Chart | X-axis: [Net Profit] (3-year total), Y-axis: [Profit YoY %], Size: [Avg Daily Units], Color: dim_product[subcategory], Details: dim_product[subcategory] | **ADD REFERENCE LINES**: Vertical line at median [Net Profit], Horizontal line at median [Profit YoY %]. Creates 4 quadrants: Upper-right = STARS (grow), Lower-right = CASH COWS (hold), Upper-left = QUESTION MARKS (review), Lower-left = DOGS (sunset). Label quadrants with text boxes | **THE CHART** — synthesizes profit, growth, and velocity. Bubble size shows volume |
| 2 | EXPAND Card | Text Box | Manual text: "Expand: Accessories, Commuter, Components — high profit, positive growth, stable demand" | Bold title, readable font | Recommendation quadrant |
| 3 | HOLD Card | Text Box | Manual text: "Hold: Road Bikes, Hardtail — cash cows, consistent profit, lower growth" | Bold title, readable font | Recommendation quadrant |
| 4 | REVIEW Card | Text Box | Manual text: "Review: Bikepacking, Enduro — declining profit, high volatility, assess position" | Bold title, readable font | Recommendation quadrant |
| 5 | SUNSET Card | Text Box | Manual text: "Sunset: Gravel — -3% YoY, low velocity, margin pressure. Consider discontinuation" | Bold title, readable font | Recommendation quadrant |
| 6 | Decision Scorecard | Table | Columns: dim_product[subcategory], [Net Profit], [Profit YoY %], [Coefficient of Variation], [Return Rate], [Avg Daily Units] | Sort by [Net Profit] descending. **Conditional format entire rows**: Green (strong: high profit, positive growth, low CV), Amber (medium: mixed signals), Red (weak: low profit, negative growth, high CV, high return rate). This is the **printable table for planning meetings** | Comprehensive scorecard |

### Formatting Standards
- Portfolio scatter: Large, easy to read. Bubble labels optional but helpful
- Recommendation cards: Distinct colors (e.g., green for EXPAND, amber for HOLD, orange for REVIEW, red for SUNSET)
- Scorecard: Printable format, bold headers, high contrast conditional formatting

---

## Formatting Standards (Global)

Apply these across **all pages**:

| Element | Format | Example |
|---------|--------|---------|
| **Currency** | Dollar sign, no decimals, thousands separator | $1,234,567 |
| **Percentage** | 1 decimal place, % symbol | 46.2% |
| **Units** | Thousands separator, no decimals | 182,304 |
| **Conditional Formatting - Positive** | Green (RGB 0, 176, 80 or similar) | Growth, profit, low returns |
| **Conditional Formatting - Negative** | Red (RGB 255, 0, 0 or similar) | Decline, loss, high returns |
| **Conditional Formatting - Neutral** | Amber/Orange (RGB 255, 192, 0 or similar) | Watch, mixed signals |
| **Sort Order** | Month/Day fields sorted by calendar order, NOT alphabetically | Monday (not "Monday" alphabetically after Friday) |

---

## Key Analytical Patterns to Surface

Ensure visuals highlight these patterns:

1. **Accessories are the volume engine**: ~55 units/day, +15% YoY, low volatility, 60% margin → massive absolute profit
2. **Road Bikes are high-margin but lower volume**: ~3/day, best unit margins but lower total dollars
3. **Gravel is the underperformer**: -3% YoY, volatile, low velocity → consider sunset
4. **Hybrid is the growth story**: +12% YoY, driven by Commuter subcategory
5. **Mid-tier dominates absolute profit**: Despite Lower tier highest volume and Upper tier best margins
6. **Promotions erode margin** by ~6 percentage points, concentrate Oct-Dec
7. **Returns hit Lower tier hardest**: 7% return rate compounds thin margins
8. **Seasonality**: Bikes peak June-July, parts flat year-round; Saturdays +30%, Mondays -30%

---

## Implementation Checklist

- [ ] Page 1: Executive Summary — 5 KPI cards + 3 charts
- [ ] Page 2: Profit Contribution — 3 KPI cards + 4 visuals (matrix, waterfall, scatter, stacked bar)
- [ ] Page 3: Trend & Growth — 6 YoY cards + 3 trend visuals (line, bar, small multiples)
- [ ] Page 4: Seasonality & Velocity — Heat map + 3 operational visuals (bar, line, margin erosion)
- [ ] Page 5: Stability — 3 KPI cards + 4 stability visuals (range, table, stacked, scatter)
- [ ] Page 6: Decision Support — Portfolio scatter + 4 recommendation cards + scorecard
- [ ] Global slicers synced across all 6 pages
- [ ] All formatting applied (currency, %, thousands separator, conditional formatting)
- [ ] All sort orders correct (month by calendar, day by weekday, descending by measure where specified)
- [ ] Title and description added to each page
- [ ] Background colors/themes consistent
- [ ] Drill-down enabled on hierarchy matrix (Page 2)

---

## Notes for Implementation

1. **Hierarchy Drill**: Page 2 matrix must have drill-down enabled on category → subcategory → tier
2. **Conditional Formatting**: Must be applied to text fields (YoY %, CV, Return Rate) and data bars (Profit Contribution %)
3. **Reference Lines**: Page 6 portfolio scatter should have median reference lines to create quadrants
4. **Text Boxes**: Recommendation cards (Page 6) are static text; manually author with business messaging
5. **Month/Day Sorting**: Critical that month_name sorts 1-12 (not alphabetically) and day_of_week sorts Mon-Sun (not alphabetically)
6. **Date Grain**: Trend charts aggregated to Month grain; heat map also Month grain for clarity
7. **Slicer Sync**: All 6 slicers must cross-filter all visuals on every page

---

## Measures Reference

All measures are in the "01 - Overview" table, organized in folders:

**Available for use:**
- Core metrics: Total Revenue, Total Cost, Gross Profit, Net Profit, Total Units, Overall Margin %, Avg Selling Price, Avg Cost Price
- Returns: Return Count, Total Transactions, Return Rate, Return Profit Loss
- Profit contribution: Profit Contribution %, Profit Contribution % (Category Only)
- Year-over-year: Net Profit Prior Year, Revenue Prior Year, Units Prior Year, Profit YoY Change, Profit YoY %, Revenue YoY %
- Velocity & operations: Days in Period, Avg Daily Units, Avg Daily Profit
- Promo analysis: Full Price Margin, Promo Margin, Margin Erosion, Promo Rate
- Stability (advanced): Monthly Profit Avg, Monthly Profit StdDev, Coefficient of Variation

**Dimensions available:**
- dim_product[category, subcategory, tier, brand, supplier, frame_material, groupset]
- dimDate[year, quarter, month, month_name, week, day_of_week, day_of_month, is_weekend, fiscal_year, fiscal_quarter, date]
- dim_customer_segment[segment_name]
- dim_promotion[promo_type, discount_pct]
- fact_daily_sales[all raw columns visible for row-level detail if needed]

---

**Ready for Claude Code to build visuals!**
