# =============================================================================
# Bike Retailer Star Schema Data Generator (v2 — Enriched)
# 3 years of daily data with:
#   - Product hierarchy: category > subcategory > tier
#   - Customer segments
#   - Promotions & discounts
#   - Return flags
#   - pointblank validation (optional)
# =============================================================================

library(dplyr)
library(lubridate)
library(tidyr)

set.seed(42)

# --- Configuration -----------------------------------------------------------

start_date <- as.Date("2023-01-01")
end_date   <- as.Date("2025-12-31")
all_dates  <- seq.Date(start_date, end_date, by = "day")

# =============================================================================
# DIMENSION: Products (category > subcategory > tier)
# =============================================================================

# --- Subcategories within each category ---
# sub_share = fraction of the parent category's daily volume

subcategories <- tribble(

  ~category,         ~subcategory,       ~sub_share,
  "Road Bikes",      "Race Road",         0.55,
  "Road Bikes",      "Endurance Road",    0.45,
  "Gravel Bikes",    "Race Gravel",       0.40,
  "Gravel Bikes",    "Endurance Gravel",  0.60,
  "Mountain Bikes",  "Hardtail",          0.45,
  "Mountain Bikes",  "Downhill",          0.25,
  "Mountain Bikes",  "Enduro",            0.30,
  "Hybrid Bikes",    "Commuter",          0.65,
  "Hybrid Bikes",    "Bikepacking",       0.35,
  "Components",      "Components",        1.00,
  "Accessories",     "Accessories",       1.00
)

# --- Three tiers per bike subcategory ---
# Upper: carbon + top groupset (Dura-Ace / Red), lowest volume, best margin
# Mid:   carbon or steel + mid groupset (Ultegra / Force)
# Lower: aluminum + entry groupset (105 / Rival), highest volume, thinnest margin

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
  "Components",      18,                5.0,             100,        200,        0.42,         0.10,
  "Accessories",     50,               12.0,              25,         55,        0.40,         0.15
)

# --- Build full product dimension: subcategory × tier ---

bike_categories <- c("Road Bikes", "Mountain Bikes", "Gravel Bikes", "Hybrid Bikes")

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
    product_cost_ratio = tier_cost_ratio,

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

    # --- Brand ---
    brand = case_when(
      category == "Road Bikes"     ~ sample(c("Trek", "Specialized", "Giant", "Cannondale"), n(), replace = TRUE),
      category == "Mountain Bikes" ~ sample(c("Santa Cruz", "Yeti", "Trek", "Giant"), n(), replace = TRUE),
      category == "Gravel Bikes"   ~ sample(c("Cervelo", "Canyon", "Salsa", "Specialized"), n(), replace = TRUE),
      category == "Hybrid Bikes"   ~ sample(c("Trek", "Giant", "Cannondale", "Marin"), n(), replace = TRUE),
      category == "Components"     ~ sample(c("Shimano", "SRAM", "Campagnolo"), n(), replace = TRUE),
      category == "Accessories"    ~ sample(c("Giro", "Bontrager", "Topeak", "CamelBak"), n(), replace = TRUE)
    ),

    # --- Supplier ---
    supplier = case_when(
      category %in% bike_categories ~ "QBP Distribution",
      category == "Components"      ~ "J&B Importers",
      category == "Accessories"     ~ "HLC / BTI"
    ),

    # --- Clean tier for non-bike categories ---
    tier = ifelse(!category %in% bike_categories, NA_character_, tier)
  ) %>%
  select(
    product_id, category, subcategory, tier, brand, supplier,
    frame_material, groupset,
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

get_seasonality <- function(month, category) {
  if (category %in% c("Accessories", "Components")) parts_season[month]
  else bike_season[month]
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
    avg_cost_price     = round(base_selling_price * product_cost_ratio * runif(1, 0.95, 1.05), 2),

    # --- Derived metrics ---
    total_revenue   = round(units_sold * avg_selling_price, 2),
    total_cost      = round(units_sold * avg_cost_price, 2),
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
    units_sold, avg_selling_price, avg_cost_price,
    total_revenue, total_cost, absolute_profit, margin_percent,
    is_return, net_profit
  )

# =============================================================================
# SUMMARY CHECKS
# =============================================================================

cat("\n===== DATA GENERATION COMPLETE =====\n\n")
cat("Fact table rows:", nrow(fact_daily_sales), "\n")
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

cat("\n--- Profit by Tier (bikes only) ---\n")
fact_daily_sales %>%
  filter(!is.na(tier)) %>%
  group_by(tier) %>%
  summarise(
    total_profit = scales::dollar(sum(absolute_profit)),
    avg_margin   = paste0(round(mean(margin_percent[margin_percent > 0]), 1), "%"),
    .groups = "drop"
  ) %>%
  print()

cat("\n--- Promo vs Full Price ---\n")
fact_daily_sales %>%
  mutate(promo_flag = ifelse(promo_id > 0, "Promoted", "Full Price")) %>%
  group_by(promo_flag) %>%
  summarise(
    rows         = n(),
    total_profit = scales::dollar(sum(absolute_profit)),
    avg_margin   = paste0(round(mean(margin_percent[margin_percent > 0]), 1), "%"),
    .groups = "drop"
  ) %>%
  print()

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
#   col_vals_expr(
#     expr = ~ abs(total_revenue - (units_sold * avg_selling_price)) < 0.02
#   ) %>%
#   col_vals_in_set(columns = product_id, set = dim_product$product_id) %>%
#   col_vals_in_set(columns = segment_id, set = dim_customer_segment$segment_id) %>%
#   col_vals_in_set(columns = promo_id, set = dim_promotion$promo_id) %>%
#   col_vals_gt(
#     columns = avg_selling_price, value = 0,
#     preconditions = ~ . %>% filter(units_sold > 0)
#   ) %>%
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
         frame_material, groupset)

write.csv(fact_daily_sales,      file.path(output_dir, "fact_daily_sales.csv"),      row.names = FALSE)
write.csv(dim_date,              file.path(output_dir, "dim_date.csv"),              row.names = FALSE)
write.csv(dim_product_export,    file.path(output_dir, "dim_product.csv"),           row.names = FALSE)
write.csv(dim_customer_segment,  file.path(output_dir, "dim_customer_segment.csv"),  row.names = FALSE)
write.csv(dim_promotion,         file.path(output_dir, "dim_promotion.csv"),         row.names = FALSE)

cat("\n--- Files exported ---\n")
cat("1. fact_daily_sales.csv       (", nrow(fact_daily_sales), "rows )\n")
cat("2. dim_date.csv               (", nrow(dim_date), "rows )\n")
cat("3. dim_product.csv            (", nrow(dim_product_export), "rows )\n")
cat("4. dim_customer_segment.csv   (", nrow(dim_customer_segment), "rows )\n")
cat("5. dim_promotion.csv          (", nrow(dim_promotion), "rows )\n")
cat("\nStar schema relationships:\n")
cat("  fact[date_key]    -> dim_date[date_key]\n")
cat("  fact[product_id]  -> dim_product[product_id]\n")
cat("  fact[segment_id]  -> dim_customer_segment[segment_id]\n")
cat("  fact[promo_id]    -> dim_promotion[promo_id]\n")
cat("\nReady for Power BI import.\n")
