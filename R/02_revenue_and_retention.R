# Q1 (revenue) and Q2 (retention): run the SQL, save tables and charts.

source("R/helpers.R")
con <- connect_db(read_only = TRUE)

# ---- Q1. Monthly revenue ----------------------------------------------------
monthly <- query_sql_file(con, "sql/01_revenue_monthly.sql")
save_table(monthly, "01_revenue_monthly")

p <- ggplot(monthly, aes(month)) +
  geom_col(aes(y = revenue), fill = COL_MAIN, alpha = 0.35, width = 25) +
  geom_line(aes(y = revenue_3m_avg), colour = COL_MAIN, linewidth = 1) +
  geom_point(aes(y = revenue_3m_avg), colour = COL_MAIN, size = 2) +
  scale_y_continuous(labels = brl_m, breaks = seq(0, 1e6, 2.5e5),
                     expand = expansion(mult = c(0, 0.05))) +
  scale_x_date(breaks = seq(as.Date("2017-01-01"), as.Date("2018-07-01"), by = "2 months"),
               labels = month_label) +
  labs(title = "Monthly revenue, Jan 2017 - Aug 2018",
       subtitle = "Bars: monthly revenue (item prices, excluding freight). Line: 3-month moving average.",
       x = NULL, y = NULL,
       caption = "Source: Olist Brazilian E-commerce dataset. Canceled and unavailable orders excluded.") +
  theme_portfolio()
save_plot(p, "01_revenue_monthly")

# ---- Q1. Revenue by category -------------------------------------------------
by_cat <- query_sql_file(con, "sql/02_revenue_by_category.sql")
save_table(by_cat, "02_revenue_by_category")

top10 <- head(by_cat, 10)
top10$category <- factor(top10$category, levels = rev(top10$category))
p <- ggplot(top10, aes(share_pct, category)) +
  geom_col(fill = COL_MAIN, width = 0.7) +
  geom_text(aes(label = sprintf("%.1f%%", share_pct)), hjust = -0.15,
            colour = "#52514e", size = 3.5) +
  scale_x_continuous(labels = function(x) paste0(x, "%"),
                     expand = expansion(mult = c(0, 0.12))) +
  labs(title = "Top 10 categories by share of revenue",
       subtitle = sprintf("Together they make %.0f%% of revenue (%d categories in total)",
                          top10$cumulative_share_pct[10], nrow(by_cat)),
       x = "Share of revenue, Jan 2017 - Aug 2018", y = NULL,
       caption = "Source: Olist Brazilian E-commerce dataset.") +
  theme_portfolio() +
  theme(panel.grid.major.y = element_blank())
save_plot(p, "02_revenue_by_category", height = 5)

# ---- Q1. Contribution to growth ---------------------------------------------
growth <- query_sql_file(con, "sql/03_category_growth.sql")
save_table(growth, "03_category_growth")

g10 <- head(growth, 10)
g10$category <- factor(g10$category, levels = rev(g10$category))
p <- ggplot(g10, aes(contribution_to_growth_pct, category)) +
  geom_col(fill = COL_MAIN, width = 0.7) +
  geom_text(aes(label = sprintf("%.1f%%", contribution_to_growth_pct)), hjust = -0.15,
            colour = "#52514e", size = 3.5) +
  scale_x_continuous(labels = function(x) paste0(x, "%"),
                     expand = expansion(mult = c(0, 0.12))) +
  labs(title = "Which categories drove the growth?",
       subtitle = "Share of the total revenue increase, Jan-Aug 2018 vs Jan-Aug 2017",
       x = "Contribution to year-over-year growth", y = NULL,
       caption = "Source: Olist Brazilian E-commerce dataset.") +
  theme_portfolio() +
  theme(panel.grid.major.y = element_blank())
save_plot(p, "03_category_growth", height = 5)

# ---- Q2. Cohort retention heatmap -------------------------------------------
cohorts <- query_sql_file(con, "sql/04_cohort_retention.sql")
save_table(cohorts, "04_cohort_retention")

heat <- subset(cohorts, month_number >= 1 & month_number <= 12)
heat$cohort_label <- factor(format(heat$cohort_month, "%Y-%m"),
                            levels = rev(sort(unique(format(heat$cohort_month, "%Y-%m")))))
p <- ggplot(heat, aes(factor(month_number), cohort_label, fill = retention_pct)) +
  geom_tile(colour = "#fcfcfb", linewidth = 0.6) +
  geom_text(aes(label = sprintf("%.1f", retention_pct),
                colour = retention_pct > 0.6 * max(retention_pct)), size = 2.8) +
  scale_colour_manual(values = c(`TRUE` = "#ffffff", `FALSE` = "#0b0b0b"), guide = "none") +
  scale_fill_gradientn(colours = SEQ_BLUES, name = "% of cohort\nbuying again") +
  labs(title = "Customer retention by cohort",
       subtitle = "% of each first-purchase cohort that ordered again N months later",
       x = "Months since first purchase", y = "Cohort (month of first purchase)",
       caption = "Customers identified by customer_unique_id. Source: Olist Brazilian E-commerce dataset.") +
  theme_portfolio() +
  theme(panel.grid = element_blank())
save_plot(p, "04_cohort_retention", width = 9, height = 7)

# ---- Q2. Overall repeat rate --------------------------------------------------
repeat_stats <- query_sql_file(con, "sql/05_repeat_customers.sql")
save_table(repeat_stats, "05_repeat_customers")
print(repeat_stats)

dbDisconnect(con, shutdown = TRUE)
