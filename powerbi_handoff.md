# Power BI Data Model & DAX Handoff
## Bike Retailer Profitability Dashboard

You are building a Power BI data model and DAX measures for a bike retailer profitability dashboard. The dashboard tells the story of a mid-size bike shop's product portfolio through the lens of **absolute profit contribution** — not margin percentage. This distinction is the analytical thesis of the entire report.

---

## 1. Source data

Five CSV files are provided. Load each as a separate table in Power BI.

### fact_daily_sales.csv (~31,784 rows)
The grain is one row per product per day over 3 years (2023-01-01 to 2025-12-31).

| Column | Type | Description |
|--------|------|-------------|
| date_key | Integer | YYYYMMDD join key to dim_date |
| date | Date | Transaction date |
| product_id | Integer | Join key to dim_product |
| category | Text | Top-level product category (6 values) |
| subcategory | Text | Second-level grouping (11 values) |
| tier | Text | Upper / Mid / Lower (blank for non-bike categories) |
| segment_id | Integer | Join key to dim_customer_segment |
| promo_id | Integer | Join key to dim_promotion (0 = full price) |
| units_sold | Integer | Daily units for this product |
| avg_selling_price | Decimal | Selling price (after any discount) |
| avg_cost_price | Decimal | Cost price |
| total_revenue | Decimal | units_sold × avg_selling_price |
| total_cost | Decimal | units_sold × avg_cost_price |
| absolute_profit | Decimal | total_revenue - total_cost |
| margin_percent | Decimal | (absolute_profit / total_revenue) × 100 |
| is_return | Boolean | TRUE if this row represents a returned item |
| net_profit | Decimal | absolute_profit if not returned, -absolute_profit if returned |

### dim_date.csv (1,096 rows)

| Column | Type | Description |
|--------|------|-------------|
| date_key | Integer | YYYYMMDD primary key |
| date | Date | Calendar date |
| year | Integer | Calendar year |
| quarter | Integer | 1-4 |
| month | Integer | 1-12 |
| month_name | Text | Full month name |
| week | Integer | ISO week number |
| day_of_week | Text | Full day name |
| day_of_month | Integer | 1-31 |
| is_weekend | Boolean | TRUE for Saturday/Sunday |
| fiscal_year | Integer | July-June fiscal year |
| fiscal_quarter | Integer | Fiscal quarter 1-4 |

### dim_product.csv (29 rows)

| Column | Type | Description |
|--------|------|-------------|
| product_id | Integer | Primary key |
| category | Text | Road Bikes, Mountain Bikes, Gravel Bikes, Hybrid Bikes, Components, Accessories |
| subcategory | Text | Race Road, Endurance Road, Hardtail, Downhill, Enduro, Race Gravel, Endurance Gravel, Commuter, Bikepacking, Components, Accessories |
| tier | Text | Upper / Mid / Lower (blank for Components and Accessories) |
| brand | Text | Manufacturer brand |
| supplier | Text | Distribution partner |
| frame_material | Text | Carbon, Steel, Aluminum, Titanium (blank for non-bikes) |
| groupset | Text | Drivetrain spec (blank for non-bikes) |

### dim_customer_segment.csv (4 rows)

| Column | Type | Description |
|--------|------|-------------|
| segment_id | Integer | Primary key |
| segment_name | Text | Casual, Enthusiast, Competitive, Fleet |
| segment_description | Text | Description of segment |

### dim_promotion.csv (5 rows)

| Column | Type | Description |
|--------|------|-------------|
| promo_id | Integer | Primary key (0 = no promo) |
| promo_type | Text | Full Price, Seasonal Sale, Bundle Deal, Clearance, Loyalty |
| discount_pct | Decimal | Discount as decimal (0.00 to 0.20) |
| promo_description | Text | Description of promo type |

---

## 2. Data model relationships

Create these relationships in the model. All are single-direction, one-to-many, with the dimension table on the "one" side.

| Dimension table | Key | Fact table | Key | Cardinality |
|-----------------|-----|------------|-----|-------------|
| dim_date | date_key | fact_daily_sales | date_key | 1:* |
| dim_product | product_id | fact_daily_sales | product_id | 1:* |
| dim_customer_segment | segment_id | fact_daily_sales | segment_id | 1:* |
| dim_promotion | promo_id | fact_daily_sales | promo_id | 1:* |

Mark dim_date as the date table using the `date` column. Hide the `date`, `category`, `subcategory`, `tier`, `segment_id`, and `promo_id` columns from the fact table (users should filter through dimension tables only). Hide `date_key` from both tables.

---

## 3. DAX measures

Create a dedicated Measures table (empty table, display folder organization). Group measures into the folders listed below.

### Folder: Core metrics

```dax
Total Revenue = SUM(fact_daily_sales[total_revenue])

Total Cost = SUM(fact_daily_sales[total_cost])

Gross Profit = SUM(fact_daily_sales[absolute_profit])

Net Profit = SUM(fact_daily_sales[net_profit])

Total Units = SUM(fact_daily_sales[units_sold])

Overall Margin % =
    DIVIDE([Net Profit], [Total Revenue], 0)

Avg Selling Price =
    DIVIDE([Total Revenue], [Total Units], 0)

Avg Cost Price =
    DIVIDE([Total Cost], [Total Units], 0)
```

### Folder: Returns

```dax
Return Count =
    COUNTROWS(FILTER(fact_daily_sales, fact_daily_sales[is_return] = TRUE))

Total Transactions = COUNTROWS(fact_daily_sales)

Return Rate =
    DIVIDE([Return Count], [Total Transactions], 0)

Return Profit Loss =
    CALCULATE(
        SUM(fact_daily_sales[absolute_profit]),
        fact_daily_sales[is_return] = TRUE
    )
```

### Folder: Profit contribution

```dax
Profit Contribution % =
    DIVIDE(
        [Net Profit],
        CALCULATE([Net Profit], REMOVEFILTERS(dim_product)),
        0
    )

Profit Contribution % (Category Only) =
    DIVIDE(
        [Net Profit],
        CALCULATE([Net Profit], REMOVEFILTERS(dim_product[category])),
        0
    )
```

NOTE: `REMOVEFILTERS(dim_product)` clears ALL product filters (category, subcategory, tier) so each row shows its share of the grand total. The category-only variant clears just the category filter, useful when you want subcategory contribution within a category.

### Folder: Year-over-year

```dax
Net Profit Prior Year =
    CALCULATE([Net Profit], SAMEPERIODLASTYEAR(dim_date[date]))

Revenue Prior Year =
    CALCULATE([Total Revenue], SAMEPERIODLASTYEAR(dim_date[date]))

Units Prior Year =
    CALCULATE([Total Units], SAMEPERIODLASTYEAR(dim_date[date]))

Profit YoY Change = [Net Profit] - [Net Profit Prior Year]

Profit YoY % =
    DIVIDE([Profit YoY Change], [Net Profit Prior Year], 0)

Revenue YoY % =
    DIVIDE(
        [Total Revenue] - [Revenue Prior Year],
        [Revenue Prior Year],
        0
    )
```

### Folder: Velocity & operations

```dax
Days in Period =
    DISTINCTCOUNT(fact_daily_sales[date])

Avg Daily Units =
    DIVIDE([Total Units], [Days in Period], 0)

Avg Daily Profit =
    DIVIDE([Net Profit], [Days in Period], 0)
```

### Folder: Promo analysis

```dax
Full Price Margin =
    CALCULATE(
        AVERAGE(fact_daily_sales[margin_percent]),
        fact_daily_sales[promo_id] = 0,
        fact_daily_sales[margin_percent] > 0
    )

Promo Margin =
    CALCULATE(
        AVERAGE(fact_daily_sales[margin_percent]),
        fact_daily_sales[promo_id] > 0,
        fact_daily_sales[margin_percent] > 0
    )

Margin Erosion = [Full Price Margin] - [Promo Margin]

Promo Rate =
    DIVIDE(
        CALCULATE(COUNTROWS(fact_daily_sales), fact_daily_sales[promo_id] > 0),
        COUNTROWS(fact_daily_sales),
        0
    )
```

### Folder: Stability (advanced)

These measures compute profit volatility. They require careful use — they work best when the visual groups by category or subcategory and the date filter spans at least 12 months.

```dax
Monthly Profit Avg =
    AVERAGEX(
        VALUES(dim_date[month]),
        CALCULATE([Net Profit])
    )

Monthly Profit StdDev =
    VAR MonthlyProfits =
        ADDCOLUMNS(
            VALUES(dim_date[month]),
            "@MonthProfit", CALCULATE([Net Profit])
        )
    VAR AvgProfit = AVERAGEX(MonthlyProfits, [@MonthProfit])
    RETURN
        SQRTX(
            AVERAGEX(
                MonthlyProfits,
                ([@MonthProfit] - AvgProfit) ^ 2
            )
        )

Coefficient of Variation =
    DIVIDE([Monthly Profit StdDev], [Monthly Profit Avg], 0)
```

---

## 4. Dashboard pages — visual specifications

The report has 6 pages. All pages share synchronized slicers: Year, Quarter, Category, Subcategory, Tier, Segment. Place slicers in a consistent location (top of each page).

### Page 1: Executive summary

Purpose: Business health at a glance. A director should understand the shape of the business in 5 seconds.

| Visual | Type | Fields | Notes |
|--------|------|--------|-------|
| KPI card 1 | Card | [Total Revenue] | Format as currency, no decimals |
| KPI card 2 | Card | [Net Profit] | Format as currency, no decimals |
| KPI card 3 | Card | [Overall Margin %] | Format as percentage, 1 decimal |
| KPI card 4 | Card | [Total Units] | Format with thousands separator |
| KPI card 5 | Card | [Return Rate] | Format as percentage, 1 decimal |
| Profit by category | Clustered bar chart | Axis: dim_product[category], Values: [Net Profit], Legend: dim_date[year] | Sort descending by Net Profit. This is the "where does the money come from" chart |
| Profit share | Donut chart | Legend: dim_product[category], Values: [Net Profit] | Shows proportion of total profit per category |
| Monthly trend | Line chart | X-axis: dim_date[date] (month grain), Values: [Net Profit], Legend: dim_date[year] | Shows overall trajectory across 3 years |

### Page 2: Profit contribution (the core thesis page)

Purpose: Prove that absolute profit dollars matter more than margin percentage. The central argument of the entire dashboard.

| Visual | Type | Fields | Notes |
|--------|------|--------|-------|
| KPI card 1 | Card | Highest profit category (text, manually set or use TOPN) | |
| KPI card 2 | Card | Highest margin category | |
| KPI card 3 | Card | Top 2 categories' combined profit contribution % | |
| Profit anatomy matrix | Matrix | Rows: dim_product[category] > dim_product[subcategory] > dim_product[tier] (drill hierarchy). Values: [Total Units], [Avg Selling Price], [Avg Cost Price], [Net Profit], [Overall Margin %], [Profit Contribution %] | Sort by Net Profit descending. Enable drill-down. Add data bars conditional formatting on Profit Contribution %. This is the centrepiece visual. |
| Monthly profit share | 100% stacked bar chart | X-axis: dim_date[month_name], Values: [Net Profit], Legend: dim_product[category] | Shows which categories own each month's profit |
| Profit waterfall | Waterfall chart | Category: dim_product[category], Values: [Net Profit] | Shows how each category builds up to total profit |
| Margin vs profit scatter | Scatter chart | X-axis: [Net Profit], Y-axis: [Overall Margin %], Size: [Total Units], Details: dim_product[subcategory] | The "trap" exposed: high-margin/low-profit dots vs low-margin/high-profit dots. This is the visual that makes the "don't chase margin %" argument. |

### Page 3: Trend & growth

Purpose: Show which product lines are growing, shrinking, or flat. Separate structural trends from noise.

| Visual | Type | Fields | Notes |
|--------|------|--------|-------|
| YoY cards (6) | Cards | [Profit YoY %] filtered to each category | One card per category. Color green if positive, red if negative. Accessories +15%, Gravel -3% |
| 36-month trend | Line chart | X-axis: dim_date[date] (month grain), Values: [Net Profit], Legend: dim_product[category] | Full 3-year view, one line per category. Diverging trajectories tell the story. |
| YoY by subcategory | Clustered bar chart | Axis: dim_product[subcategory], Values: [Profit YoY %] | Conditional format green/red. Drill into which models drive growth. |
| Tier trends (small multiples) | Small multiples (line chart) | X-axis: dim_date[date] (month grain), Values: [Net Profit], Legend: dim_product[tier], Small multiple: dim_product[category] | One mini chart per category, each showing 3 tier lines. Reveals whether growth comes from premium or volume. Only meaningful for bike categories. |

### Page 4: Seasonality & velocity

Purpose: Operational intelligence — when to stock up, when to promote, which products move fastest.

| Visual | Type | Fields | Notes |
|--------|------|--------|-------|
| Seasonal heat map | Matrix with conditional formatting | Rows: dim_date[month_name], Columns: dim_product[category], Values: [Avg Daily Profit] | Background color conditional formatting (color scale). June/July should glow hot for bikes, stay moderate for accessories. |
| Velocity bar | Bar chart | Axis: dim_product[subcategory], Values: [Avg Daily Units] | Sort descending. Accessories at ~55/day, bikepacking at bottom. |
| Day-of-week pattern | Line chart | X-axis: dim_date[day_of_week], Values: [Avg Daily Profit], Legend: dim_product[category] | Saturday spike, Monday trough. Informs staffing and promo timing. Sort day_of_week by weekday order (Mon-Sun), not alphabetically. |
| Promo margin erosion | Clustered bar chart | X-axis: dim_date[month_name], Values: [Full Price Margin] and [Promo Margin] as two bars | Gap between bars = margin erosion. Shows promos concentrate Oct-Dec. |

### Page 5: Profit stability

Purpose: Risk assessment. Volatility matters — a consistent $40K/month may be worth more than a volatile $50K/month.

| Visual | Type | Fields | Notes |
|--------|------|--------|-------|
| KPI card 1 | Card | Most stable category (lowest CV) | |
| KPI card 2 | Card | Most volatile category (highest CV) | |
| KPI card 3 | Card | [Return Profit Loss] | Total profit lost to returns |
| Profit range chart | Range/error bar chart (or clustered bar showing min/max) | Category: dim_product[category], Values: min and max monthly profit | Wide bars = volatile, narrow = stable. Use a custom visual or bullet chart if built-in options are limited. |
| CV table | Table | Columns: dim_product[subcategory], [Monthly Profit Avg], [Monthly Profit StdDev], [Coefficient of Variation] | Sort by CV ascending. Conditional format: green for low CV, red for high. |
| Return cost by tier | Stacked bar chart | Axis: dim_product[tier], Values: [Return Profit Loss], Legend: dim_product[category] | Lower tier at 7% return rate erodes thin margins hardest |
| Stability vs size scatter | Scatter chart | X-axis: [Monthly Profit Avg], Y-axis: [Coefficient of Variation], Details: dim_product[subcategory] | Ideal = bottom-right (big profit, low volatility) |

### Page 6: Product mix decision support

Purpose: Synthesize everything into actionable recommendations. This is the page a director reads.

| Visual | Type | Fields | Notes |
|--------|------|--------|-------|
| Portfolio scatter | Scatter chart | X-axis: [Net Profit] (3-year total), Y-axis: [Profit YoY %], Size: [Avg Daily Units], Color: [Coefficient of Variation] (or fixed by subcategory), Details: dim_product[subcategory] | Add constant reference lines at median X and median Y to create 4 quadrants. Upper-right = Stars, Lower-right = Cash cows, Upper-left = Question marks, Lower-left = Dogs. This is THE chart. |
| Recommendation cards | Text boxes (manually authored) | n/a | Four cards: EXPAND (Accessories, Commuter, Components), HOLD (Road Bikes, Hardtail), REVIEW (Bikepacking, Enduro), SUNSET (Gravel). These are manual annotations — the data on the other pages supports these conclusions. |
| Decision scorecard | Table | Columns: dim_product[subcategory], [Net Profit], [Profit YoY %], [Coefficient of Variation], [Return Rate], [Avg Daily Units] | Conditional format entire rows green/amber/red. This is the printable table for planning meetings. |
| Segment by category | Stacked bar chart | Axis: dim_product[category], Values: [Net Profit], Legend: dim_customer_segment[segment_name] | Safety check: if sunsetting Gravel, which customer segments are affected? |

---

## 5. Formatting standards

- Currency: no decimals, dollar sign, thousands separator ($1,234,567)
- Percentages: 1 decimal place (46.2%)
- Units: thousands separator, no decimals (182,304)
- Conditional formatting colors: green for positive/good, red for negative/bad, amber for neutral/watch
- Sort day_of_week fields by weekday order, not alphabetically (create a sort column if needed)
- Sort month_name by month number, not alphabetically

---

## 6. Key analytical context

The data was generated with deliberate patterns that the dashboard should surface:

- **Accessories** are the volume engine: ~55 units/day, 15% YoY growth, low volatility, 60% margin. They generate massive absolute profit despite not being the highest-margin category.
- **Road Bikes** are the profit powerhouse per-unit but lower volume (~3/day). Upper tier has best margins but lowest total dollars.
- **Gravel Bikes** are the underperformer: declining -3% YoY, volatile, low velocity. Both subcategories (Race and Endurance Gravel) show this pattern.
- **Hybrid Bikes** are the growth story: +12% YoY, driven by Commuter subcategory.
- **Components** are steady mid-performers with consistent demand.
- **Tier profitability is counterintuitive**: Mid tier generates the most absolute profit despite Lower tier having highest volume and Upper tier having best margins. This reinforces the "don't chase margin %" thesis at the tier level too.
- **Promotions erode margin** by ~6 percentage points and cluster in off-season months (Oct-Dec).
- **Returns hit Lower tier hardest** at 7% rate, compounding against thin margins.
- **Seasonality**: bikes peak June-July, parts/accessories are flatter year-round. Saturdays are 30% above average, Mondays 30% below.
