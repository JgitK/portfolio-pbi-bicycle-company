# =============================================================================
# Bike Retailer Star Schema Data Generator (v3 — Margin / COGS layer)
# 3 years of daily data with:
#   - Product hierarchy: category > subcategory > tier (now incl. E-Bikes)
#   - Customer segments
#   - Promotions & discounts
#   - Return flags
#   - Tariff-aware landed cost (country_of_origin + Feb-2025 tariff shock)  <-- NEW
#   - Margin give-away fields (list_revenue, discount_dollars, tariff $)     <-- NEW
#   - fact_service: service/repair as its own margin engine                  <-- NEW
#   - pointblank validation (optional)
#
# NOTE ON SCOPE: this generator builds the RELIABLE, high-confidence side of
# the model (POS-automatic sales + service). The competitor-pricing /
# price-match / interactions / capture_confidence layer is transaction-grain
# and lives in the SEPARATE price-sensitivity generator, not here.
# =============================================================================

library(dplyr)
library(lubridate)
library(tidyr)

set.seed(42)

# --- Configuration -----------------------------------------------------------

start_date <- as.Date("2023-01-01")
end_date   <- as.Date("2025-12-31")
all_dates  <- seq.Date(start_date, end_date, by = "day")

# Date the 2025 tariff regime steps up (models the real 2025 tariff shock).
# Before this date: pre-2025 rates. On/after: elevated 2025+ rates.
tariff_shock_date <- as.Date("2025-02-01")

# =============================================================================
# DIMENSION: Tariffs (by country of origin)  <-- NEW
# =============================================================================
# Landed cost = manufacturing cost x (1 + tariff_rate). Rates approximate the
# real 2026 landscape: China hit hardest; sourcing shifts to Taiwan / Vietnam /
# Cambodia soften the blow. E-bikes carry an extra battery-tariff surcharge.

dim_tariff <- tribble(
  ~country_of_origin, ~tariff_pre2025, ~tariff_2025plus,
  "China",             0.25,            0.56,
  "Taiwan",            0.04,            0.31,
  "Vietnam",           0.03,            0.30,
  "Cambodia",          0.02,            0.19,
  "Japan",             0.02,            0.15
)

# Extra tariff loaded onto e-bikes regardless of origin (lithium battery duty
# rose from 7.5% -> 25% in 2026). Applied on top of the origin rate.
ebike_battery_surcharge <- 0.10

# =============================================================================
# DIMENSION: Products (category > subcategory > tier)
# =============================================================================

# --- Subcategories within each category ---
# sub_share = fraction of the parent category's daily volume

subcategories <- tribble(

  ~category,         ~subcategory,         ~sub_share,
  "Road Bikes",      "Race Road",           0.55,
  "Road Bikes",      "Endurance Road",      0.45,
  "Gravel Bikes",    "Race Gravel",         0.40,
  "Gravel Bikes",    "Endurance Gravel",    0.60,
  "Mountain Bikes",  "Hardtail",            0.45,
  "Mountain Bikes",  "Downhill",            0.25,
  "Mountain Bikes",  "Enduro",              0.30,
  "Hybrid Bikes",    "Commuter",            0.65,
  "Hybrid Bikes",    "Bikepacking",         0.35,
  # --- E-Bikes (NEW): utility/commuter is the real growth driver -------------
  "E-Bikes",         "Commuter E-Bike",     0.58,
  "E-Bikes",         "Performance E-Bike",  0.42,
  "Components",      "Components",           1.00,
  "Accessories",     "Accessories",         1.00
)

# --- Three tiers per bike subcategory ---
# Upper: carbon + top groupset (Dura-Ace / Red), lowest volume, best margin
# Mid:   carbon or steel + mid groupset (Ultegra / Force)
# Lower: aluminum + entry groupset (105 / Rival), highest volume, thinnest margin
# NOTE: tier_cost_ratio is now the PRE-TARIFF manufacturing cost ratio.

tiers <- tribble(
  ~tier,    ~tier_volume_share, ~tier_price_mult, ~tier_cost_ratio,
  "Upper",  0.15,               1.60,             0.45,
  "Mid",    0.35,               1.00,             0.50,
  "Lower",  0.50,               0.65,             0.58
)

# --- Base category parameters (the "anchor" before sub/tier splits) ---

categories <- tribble(
  ~category,         ~base_units_mean, ~base_units_sd, ~price_low, ~price_high, ~cost_ratio, ~annual_growth,
  "Road Bikes",       3,                1.5,            1100,       1500,        0.50,         0.08,
  "Mountain Bikes",   4,                2.0,             900,       1100,        0.50,         0.05,
  "Gravel Bikes",     1.5,              1.0,             850,        950,        0.50,        -0.03,
  "Hybrid Bikes",     2,                1.2,             600,        800,        0.52,         0.12,
  "E-Bikes",          2.5,              1.3,            2800,       4200,        0.60,         0.18,   # NEW: high price, strong growth
  "Components",      18,                5.0,             100,        200,        0.42,         0.10,
  "Accessories",     50,               12.0,              25,         55,        0.40,         0.15
)

# --- Build full product dimension: subcategory × tier ---
# E-Bikes are treated as "bikes" so they get the 3-tier / frame / groupset logic.

bike_categories <- c("Road Bikes", "Mountain Bikes", "Gravel Bikes", "Hybrid Bikes", "E-Bikes")

dim_product <- subcategories %>%
  left_join(categories, by = "category") %>%
  crossing(tiers) %>%
  # Bikes get 3 tiers; Components/Accessories stay as single "Mid" row
  filter(
    (category %in% bike_categories) |
    (!category %in% bike_categories & tier == "Mid")
  ) %>%
  mutate(
    product_id = row_number(),

    # --- Volume: parent × subcategory share × tier share ---
    product_units_mean = base_units_mean * sub_share * tier_volume_share,
    product_units_sd   = base_units_sd * sub_share * tier_volume_share * 0.8,

    # --- Pricing adjusted by tier multiplier ---
    product_price_low  = round(price_low * tier_price_mult, 0),
    product_price_high = round(price_high * tier_price_mult, 0),
    product_cost_ratio = tier_cost_ratio,   # pre-tariff manufacturing ratio

    # --- Frame material ---
    frame_material = case_when(
      !category %in% bike_categories ~ NA_character_,
      tier == "Upper" & subcategory %in% c("Endurance Gravel", "Bikepacking") ~
        sample(c("Carbon", "Titanium"), n(), replace = TRUE, prob = c(0.4, 0.6)),
      tier == "Upper" ~ "Carbon",
      tier == "Mid"   ~ sample(c("Carbon", "Steel"), n(), replace = TRUE, prob = c(0.6, 0.4)),
      tier == "Lower" ~ "Aluminum"
    ),

    # --- Groupset ---
    groupset = case_when(
      !category %in% bike_categories ~ NA_character_,
      tier == "Upper" ~ sample(c("Shimano Dura-Ace", "SRAM Red"), n(), replace = TRUE),
      tier == "Mid"   ~ sample(c("Shimano Ultegra", "SRAM Force"), n(), replace = TRUE),
      tier == "Lower" ~ sample(c("Shimano 105", "SRAM Rival"), n(), replace = TRUE)
    ),

    # --- Brand (E-Bikes get an e-bike-specific brand set) ---
    brand = case_when(
      category == "E-Bikes"        ~ sample(c("Specialized", "Trek", "Giant", "Aventon", "Rad Power", "Canyon"), n(), replace = TRUE),
      category == "Road Bikes"     ~ sample(c("Trek", "Specialized", "Giant", "Cannondale"), n(), replace = TRUE),
      category == "Mountain Bikes" ~ sample(c("Santa Cruz", "Yeti", "Trek", "Giant"), n(), replace = TRUE),
      category == "Gravel Bikes"   ~ sample(c("Cervelo", "Canyon", "Salsa", "Specialized"), n(), replace = TRUE),
      category == "Hybrid Bikes"   ~ sample(c("Trek", "Giant", "Cannondale", "Marin"), n(), replace = TRUE),
      category == "Components"     ~ sample(c("Shimano", "SRAM", "Campagnolo"), n(), replace = TRUE),
      category == "Accessories"    ~ sample(c("Giro", "Bontrager", "Topeak", "CamelBak"), n(), replace = TRUE)
    ),

    # --- Supplier (E-Bikes checked first, before the generic bike branch) ---
    supplier = case_when(
      category == "E-Bikes"         ~ "Direct Import (Asia)",
      category %in% bike_categories ~ "QBP Distribution",
      category == "Components"      ~ "J&B Importers",
      category == "Accessories"     ~ "HLC / BTI"
    ),

    # --- Country of origin (NEW) — drives the tariff on landed cost ---
    # E-Bikes checked first (they are in bike_categories). Complete bikes are
    # assembled in Taiwan/Vietnam/Cambodia to dodge China tariffs; e-bikes are
    # still China-heavy; components lean Japan (Shimano); accessories China.
    country_of_origin = case_when(
      category == "E-Bikes"         ~ sample(c("China", "Taiwan", "Vietnam"),    n(), replace = TRUE, prob = c(0.60, 0.25, 0.15)),
      category %in% bike_categories ~ sample(c("Taiwan", "Vietnam", "Cambodia"), n(), replace = TRUE, prob = c(0.50, 0.35, 0.15)),
      category == "Components"      ~ sample(c("Japan", "Taiwan", "China"),      n(), replace = TRUE, prob = c(0.50, 0.30, 0.20)),
      category == "Accessories"     ~ sample(c("China", "Vietnam"),             n(), replace = TRUE, prob = c(0.70, 0.30))
    ),

    # --- Clean tier for non-bike categories ---
    tier = ifelse(!category %in% bike_categories, NA_character_, tier)
  ) %>%
  select(
    product_id, category, subcategory, tier, brand, supplier,
    frame_material, groupset, country_of_origin,
    product_units_mean, product_units_sd,
    product_price_low, product_price_high, product_cost_ratio,
    annual_growth
  )

cat("Product dimension:", nrow(dim_product), "products\n")

# =============================================================================
# DIMENSION: Customer Segments
# =============================================================================

dim_customer_segment <- tribble(
  ~segment_id, ~segment_name,    ~segment_description,
  1,           "Casual",         "Weekend riders, commuters, fitness-oriented",
  2,           "Enthusiast",     "Regular riders, upgrade-minded, event participants",
  3,           "Competitive",    "Racers, club riders, performance-focused",
  4,           "Fleet",          "Rental shops, corporate wellness, bike-share programs"
)

# Market share: what fraction of all daily transactions each segment represents
segment_shares <- c("Casual" = 0.35, "Enthusiast" = 0.30, "Competitive" = 0.15, "Fleet" = 0.20)

# =============================================================================
# DIMENSION: Promotions
# =============================================================================

dim_promotion <- tribble(
  ~promo_id, ~promo_type,     ~discount_pct, ~promo_description,
  0,         "Full Price",     0.00,          "No promotion applied",
  1,         "Seasonal Sale",  0.12,          "Spring/summer clearance or holiday sale",
  2,         "Bundle Deal",    0.08,          "Bike + accessories package discount",
  3,         "Clearance",      0.20,          "End-of-model-year or overstock clearance",
  4,         "Loyalty",        0.05,          "Returning customer or membership discount"
)

# Probability that any given daily row gets a promo, by month
# Logic: peak season (May-Jul) = less discounting; shoulder/off season = more
promo_monthly_rate <- c(
  0.15, 0.15, 0.20, 0.10, 0.08, 0.05,
  0.05, 0.08, 0.15, 0.20, 0.25, 0.30
)

# =============================================================================
# DIMENSION: Service Types (NEW) — service as its own margin engine
# =============================================================================
# Service is the profit refuge: labor-heavy, high-margin, less exposed to
# tariffs and discounting than bike sales.

dim_service_type <- tribble(
  ~service_type_id, ~service_type, ~avg_ticket, ~cost_ratio, ~base_daily_mean,
  1,                "Repair",        85,          0.35,        5.0,
  2,                "Tune-Up",      120,          0.30,        3.0,
  3,                "Assembly",      75,          0.40,        2.0,
  4,                "Warranty",      45,          0.55,        1.5
)

# =============================================================================
# DIMENSION: Calendar
# =============================================================================

dim_date <- tibble(date = all_dates) %>%
  mutate(
    date_key       = as.integer(format(date, "%Y%m%d")),
    year           = year(date),
    quarter        = quarter(date),
    month          = month(date),
    month_name     = month(date, label = TRUE, abbr = FALSE),
    week           = isoweek(date),
    day_of_week    = wday(date, label = TRUE, abbr = FALSE),
    day_of_month   = day(date),
    is_weekend     = wday(date) %in% c(1, 7),
    fiscal_year    = ifelse(month >= 7, year + 1, year),
    fiscal_quarter = ((month - 7) %% 12) %/% 3 + 1
  )

# =============================================================================
# SEASONALITY & DAY-OF-WEEK EFFECTS
# =============================================================================

bike_season  <- c(0.50, 0.55, 0.80, 1.10, 1.30, 1.40, 1.35, 1.20, 1.00, 0.75, 0.55, 0.45)
parts_season <- c(0.70, 0.75, 0.85, 1.05, 1.15, 1.20, 1.20, 1.15, 1.05, 0.90, 0.80, 0.70)
# E-bikes are flatter — commuters/utility riders ride closer to year-round.
ebike_season <- c(0.80, 0.82, 0.95, 1.05, 1.15, 1.20, 1.18, 1.12, 1.05, 0.95, 0.85, 0.80)
# Service peaks hard in spring when riders bring winter-stored bikes in.
service_season <- c(0.65, 0.75, 1.15, 1.35, 1.30, 1.15, 1.05, 1.00, 1.00, 0.90, 0.75, 0.65)

get_seasonality <- function(month, category) {
  if (category == "E-Bikes")                        ebike_season[month]
  else if (category %in% c("Accessories", "Components")) parts_season[month]
  else                                              bike_season[month]
}

dow_effect <- c(
  "Sunday" = 0.85, "Monday" = 0.70, "Tuesday" = 0.80, "Wednesday" = 0.85,
  "Thursday" = 0.90, "Friday" = 1.10, "Saturday" = 1.30
)

# =============================================================================
# FACT TABLE: Daily Sales
# =============================================================================

cat("\nGenerating fact table (this takes a minute with rowwise())...\n")

fact_daily_sales <- expand.grid(
  date       = all_dates,
  product_id = dim_product$product_id,
  stringsAsFactors = FALSE
) %>%
  as_tibble() %>%
  left_join(dim_product, by = "product_id") %>%
  left_join(dim_tariff,  by = "country_of_origin") %>%   # brings tariff rate columns
  left_join(dim_date %>% select(date, month, year, day_of_week, is_weekend), by = "date") %>%
  rowwise() %>%
  mutate(
    # --- Layer 1: Trend (YoY growth/decline) ---
    years_from_start = as.numeric(difftime(date, start_date, units = "days")) / 365.25,
    trend_multiplier = (1 + annual_growth) ^ years_from_start,

    # --- Layer 2: Seasonality ---
    seasonal_multiplier = get_seasonality(month, category),

    # --- Layer 3: Day-of-week ---
    dow_multiplier = dow_effect[as.character(day_of_week)],

    # --- Combine into adjusted daily units ---
    adjusted_mean = product_units_mean * trend_multiplier * seasonal_multiplier * dow_multiplier,
    units_sold = max(0L, as.integer(round(rnorm(1, mean = adjusted_mean, sd = product_units_sd)))),

    # --- Customer segment (weighted random draw) ---
    segment_id = sample(1:4, 1, prob = segment_shares),

    # --- Promotion (probability varies by month) ---
    has_promo    = runif(1) < promo_monthly_rate[month],
    promo_id     = ifelse(has_promo, sample(1:4, 1, prob = c(0.35, 0.25, 0.20, 0.20)), 0L),
    discount_pct = dim_promotion$discount_pct[match(promo_id, dim_promotion$promo_id)],

    # --- Pricing ---
    base_selling_price = round(runif(1, product_price_low, product_price_high), 2),
    avg_selling_price  = round(base_selling_price * (1 - discount_pct), 2),

    # --- COST: pre-tariff manufacturing cost, then landed cost incl. tariff (NEW) ---
    avg_manufacturing_cost = round(base_selling_price * product_cost_ratio * runif(1, 0.95, 1.05), 2),
    # Pick the tariff regime by date; e-bikes carry the battery surcharge on top.
    tariff_rate_applied = (if (date >= tariff_shock_date) tariff_2025plus else tariff_pre2025) +
                          (if (category == "E-Bikes") ebike_battery_surcharge else 0),
    avg_cost_price = round(avg_manufacturing_cost * (1 + tariff_rate_applied), 2),

    # --- Revenue / cost / margin ---
    list_revenue    = round(units_sold * base_selling_price, 2),   # revenue at full list (no discount) NEW
    total_revenue   = round(units_sold * avg_selling_price, 2),
    discount_dollars = round(list_revenue - total_revenue, 2),     # margin given away to promo   NEW
    total_cost      = round(units_sold * avg_cost_price, 2),
    tariff_cost_dollars = round(units_sold * (avg_cost_price - avg_manufacturing_cost), 2),  # margin eaten by tariffs NEW
    absolute_profit = round(total_revenue - total_cost, 2),
    margin_percent  = ifelse(total_revenue > 0,
                             round((absolute_profit / total_revenue) * 100, 1), 0)
  ) %>%
  ungroup() %>%
  mutate(
    date_key = as.integer(format(date, "%Y%m%d")),

    # --- Return flag ---
    # Upper tier: 4% return rate (buyers know what they want)
    # Lower tier: 7% (more impulse/mismatch purchases)
    # Non-bike: 2%
    is_return = runif(n()) < case_when(
      is.na(tier)      ~ 0.02,
      tier == "Upper"  ~ 0.04,
      tier == "Mid"    ~ 0.05,
      tier == "Lower"  ~ 0.07
    ),

    # Net profit after returns (returns flip profit negative)
    net_profit = ifelse(is_return, -absolute_profit, absolute_profit)
  ) %>%
  select(
    date_key, date, product_id, category, subcategory, tier,
    segment_id, promo_id,
    units_sold, base_selling_price, avg_selling_price,
    avg_manufacturing_cost, tariff_rate_applied, avg_cost_price,
    list_revenue, total_revenue, discount_dollars,
    total_cost, tariff_cost_dollars, absolute_profit, margin_percent,
    is_return, net_profit
  )

# =============================================================================
# FACT TABLE: Daily Service (NEW) — service/repair as its own margin engine
# =============================================================================
# Grain: one row per day × service_type. Independent of bike sales (walk-in
# service work). High margin, spring-peaked, and growing (the profit refuge).

cat("Generating service fact table...\n")

service_annual_growth <- 0.10   # service revenue grows as the shop leans on it

fact_service <- expand.grid(
  date            = all_dates,
  service_type_id = dim_service_type$service_type_id,
  stringsAsFactors = FALSE
) %>%
  as_tibble() %>%
  left_join(dim_service_type, by = "service_type_id") %>%
  left_join(dim_date %>% select(date, month, day_of_week), by = "date") %>%
  mutate(
    years_from_start = as.numeric(difftime(date, start_date, units = "days")) / 365.25,
    trend_multiplier = (1 + service_annual_growth) ^ years_from_start,
    seasonal_multiplier = service_season[month],
    dow_multiplier = dow_effect[as.character(day_of_week)],
    adjusted_mean = base_daily_mean * trend_multiplier * seasonal_multiplier * dow_multiplier,
    service_count = rpois(n(), lambda = pmax(0, adjusted_mean)),
    avg_ticket_actual = round(avg_ticket * runif(n(), 0.9, 1.1), 2),
    service_revenue = round(service_count * avg_ticket_actual, 2),
    service_cost    = round(service_revenue * cost_ratio, 2),
    service_margin  = round(service_revenue - service_cost, 2),
    service_margin_pct = ifelse(service_revenue > 0,
                                round(service_margin / service_revenue * 100, 1), 0),
    date_key = as.integer(format(date, "%Y%m%d"))
  ) %>%
  select(
    date_key, date, service_type_id, service_type,
    service_count, service_revenue, service_cost, service_margin, service_margin_pct
  )

# =============================================================================
# SUMMARY CHECKS
# =============================================================================

cat("\n===== DATA GENERATION COMPLETE =====\n\n")
cat("Fact table rows:", nrow(fact_daily_sales), "\n")
cat("Service rows:    ", nrow(fact_service), "\n")
cat("Date range:", as.character(min(fact_daily_sales$date)),
    "to", as.character(max(fact_daily_sales$date)), "\n")
cat("Unique products:", n_distinct(fact_daily_sales$product_id), "\n\n")

cat("--- Annual Profit by Category ---\n")
fact_daily_sales %>%
  mutate(year = year(date)) %>%
  group_by(year, category) %>%
  summarise(total_profit = scales::dollar(sum(absolute_profit)), .groups = "drop") %>%
  pivot_wider(names_from = year, values_from = total_profit) %>%
  print()

cat("\n--- Tariff Impact: avg margin %% before vs after the 2025 shock ---\n")
fact_daily_sales %>%
  filter(units_sold > 0) %>%
  mutate(era = ifelse(date >= tariff_shock_date, "2025+ (post-shock)", "pre-2025")) %>%
  group_by(era) %>%
  summarise(
    avg_margin       = paste0(round(mean(margin_percent), 1), "%"),
    tariff_cost_paid = scales::dollar(sum(tariff_cost_dollars)),
    .groups = "drop"
  ) %>%
  print()

cat("\n--- Margin compression by country of origin (post-shock) ---\n")
fact_daily_sales %>%
  filter(units_sold > 0, date >= tariff_shock_date) %>%
  left_join(dim_product %>% select(product_id, country_of_origin), by = "product_id") %>%
  group_by(country_of_origin) %>%
  summarise(avg_margin = paste0(round(mean(margin_percent), 1), "%"), .groups = "drop") %>%
  arrange(avg_margin) %>%
  print()

cat("\n--- Discount give-away (margin handed to promos) ---\n")
fact_daily_sales %>%
  mutate(promo_flag = ifelse(promo_id > 0, "Promoted", "Full Price")) %>%
  group_by(promo_flag) %>%
  summarise(
    rows             = n(),
    discount_dollars = scales::dollar(sum(discount_dollars)),
    total_profit     = scales::dollar(sum(absolute_profit)),
    .groups = "drop"
  ) %>%
  print()

cat("\n--- Service: revenue & margin by type ---\n")
fact_service %>%
  group_by(service_type) %>%
  summarise(
    jobs        = sum(service_count),
    revenue     = scales::dollar(sum(service_revenue)),
    margin      = scales::dollar(sum(service_margin)),
    avg_margin  = paste0(round(sum(service_margin) / sum(service_revenue) * 100, 1), "%"),
    .groups = "drop"
  ) %>%
  print()

cat("\n--- Service vs bike-sale margin (the profit-refuge check) ---\n")
cat("  Bike/product avg margin %:", round(mean(fact_daily_sales$margin_percent[fact_daily_sales$units_sold > 0]), 1), "%\n")
cat("  Service avg margin %:     ",
    round(sum(fact_service$service_margin) / sum(fact_service$service_revenue) * 100, 1), "%\n")

cat("\n--- Return Rate by Tier ---\n")
fact_daily_sales %>%
  filter(!is.na(tier)) %>%
  group_by(tier) %>%
  summarise(return_rate = paste0(round(mean(is_return) * 100, 1), "%"), .groups = "drop") %>%
  print()

cat("\n--- Segment Distribution ---\n")
fact_daily_sales %>%
  left_join(dim_customer_segment, by = "segment_id") %>%
  group_by(segment_name) %>%
  summarise(
    pct_of_rows  = paste0(round(n() / nrow(fact_daily_sales) * 100, 1), "%"),
    total_profit = scales::dollar(sum(absolute_profit)),
    .groups = "drop"
  ) %>%
  print()

# =============================================================================
# POINTBLANK VALIDATION (optional)
# Install pointblank first: install.packages("pointblank")
# Think of this as a building inspector checking the house after construction.
# =============================================================================

# Uncomment to run:
#
# library(pointblank)
#
# agent <- create_agent(
#   tbl = fact_daily_sales,
#   tbl_name = "fact_daily_sales",
#   label = "Post-generation data quality check"
# ) %>%
#   col_vals_gte(columns = units_sold, value = 0) %>%
#   col_vals_between(columns = margin_percent, left = -50, right = 100) %>%
#   col_vals_gte(columns = avg_cost_price, value = 0) %>%
#   col_vals_expr(
#     expr = ~ avg_cost_price >= avg_manufacturing_cost   # landed >= pre-tariff
#   ) %>%
#   col_vals_expr(
#     expr = ~ abs(total_revenue - (units_sold * avg_selling_price)) < 0.02
#   ) %>%
#   col_vals_in_set(columns = product_id, set = dim_product$product_id) %>%
#   col_vals_in_set(columns = segment_id, set = dim_customer_segment$segment_id) %>%
#   col_vals_in_set(columns = promo_id, set = dim_promotion$promo_id) %>%
#   col_vals_not_null(columns = c(date_key, product_id, category)) %>%
#   interrogate()
#
# print(agent)

# =============================================================================
# EXPORT TO CSV
# =============================================================================

output_dir <- here::here("data-model")
if (!dir.exists(output_dir)) dir.create(output_dir, recursive = TRUE)

dim_product_export <- dim_product %>%
  select(product_id, category, subcategory, tier, brand, supplier,
         frame_material, groupset, country_of_origin)

dim_tariff_export <- dim_tariff %>%
  mutate(tariff_shock_date = tariff_shock_date)

write.csv(fact_daily_sales,      file.path(output_dir, "fact_daily_sales.csv"),      row.names = FALSE)
write.csv(fact_service,          file.path(output_dir, "fact_service.csv"),          row.names = FALSE)
write.csv(dim_date,              file.path(output_dir, "dim_date.csv"),              row.names = FALSE)
write.csv(dim_product_export,    file.path(output_dir, "dim_product.csv"),           row.names = FALSE)
write.csv(dim_customer_segment,  file.path(output_dir, "dim_customer_segment.csv"),  row.names = FALSE)
write.csv(dim_promotion,         file.path(output_dir, "dim_promotion.csv"),         row.names = FALSE)
write.csv(dim_service_type,      file.path(output_dir, "dim_service_type.csv"),      row.names = FALSE)
write.csv(dim_tariff_export,     file.path(output_dir, "dim_tariff.csv"),            row.names = FALSE)

cat("\n--- Files exported ---\n")
cat("1. fact_daily_sales.csv       (", nrow(fact_daily_sales), "rows )\n")
cat("2. fact_service.csv           (", nrow(fact_service), "rows )\n")
cat("3. dim_date.csv               (", nrow(dim_date), "rows )\n")
cat("4. dim_product.csv            (", nrow(dim_product_export), "rows )\n")
cat("5. dim_customer_segment.csv   (", nrow(dim_customer_segment), "rows )\n")
cat("6. dim_promotion.csv          (", nrow(dim_promotion), "rows )\n")
cat("7. dim_service_type.csv       (", nrow(dim_service_type), "rows )\n")
cat("8. dim_tariff.csv             (", nrow(dim_tariff_export), "rows )\n")
cat("\nStar schema relationships:\n")
cat("  fact_daily_sales[date_key]   -> dim_date[date_key]\n")
cat("  fact_daily_sales[product_id] -> dim_product[product_id]\n")
cat("  fact_daily_sales[segment_id] -> dim_customer_segment[segment_id]\n")
cat("  fact_daily_sales[promo_id]   -> dim_promotion[promo_id]\n")
cat("  dim_product[country_of_origin] -> dim_tariff[country_of_origin]\n")
cat("  fact_service[date_key]         -> dim_date[date_key]\n")
cat("  fact_service[service_type_id]  -> dim_service_type[service_type_id]\n")
cat("\nReady for Power BI import.\n")
