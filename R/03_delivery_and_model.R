# Q3. Delivery delays and reviews: descriptive view + logistic regression.

source("R/helpers.R")
con <- connect_db(read_only = TRUE)

# ---- Descriptive: negative reviews by delay bucket --------------------------
buckets <- query_sql_file(con, "sql/06_delivery_reviews.sql")
save_table(buckets, "06_delivery_reviews")
print(buckets, row.names = FALSE)

buckets$delay_bucket <- factor(buckets$delay_bucket, levels = buckets$delay_bucket)
buckets$is_late <- buckets$bucket_order >= 3
p <- ggplot(buckets, aes(delay_bucket, pct_negative, fill = is_late)) +
  geom_col(width = 0.7) +
  geom_text(aes(label = sprintf("%.0f%%", pct_negative)), vjust = -0.5,
            colour = "#0b0b0b", size = 3.8) +
  geom_text(aes(y = 0, label = sprintf("n = %s", comma(n_orders))), vjust = 1.6,
            colour = "#898781", size = 3) +
  scale_fill_manual(values = c(`FALSE` = COL_MAIN, `TRUE` = COL_ACCENT),
                    labels = c("On time or early", "Late"), name = NULL) +
  scale_y_continuous(labels = function(x) paste0(x, "%"),
                     expand = expansion(mult = c(0.08, 0.1))) +
  labs(title = "Late deliveries and negative reviews",
       subtitle = "% of orders with a 1-2 star review, by delivery date vs the date promised at checkout",
       x = NULL, y = NULL,
       caption = "Delivered orders with a review. Source: Olist Brazilian E-commerce dataset.") +
  theme_portfolio() +
  theme(legend.position = "top", legend.justification = "left",
        panel.grid.major.x = element_blank())
save_plot(p, "05_negative_by_delay")

# ---- Model data ----------------------------------------------------------------
df <- query_sql_file(con, "sql/07_model_dataset.sql")
dbDisconnect(con, shutdown = TRUE)

n_raw <- nrow(df)
df <- subset(df, !is.na(days_late) & !is.na(distance_km) & order_value > 0)
message(sprintf("Model sample: %s orders (%s dropped for missing coordinates or values)",
                comma(nrow(df)), comma(n_raw - nrow(df))))


# Delay variables (capped at 30 days so a handful of extreme values cannot
# drive the estimates):
#   late_days   days after the promised date (0 if on time)
#   early_days  days before the promised date (0 if late)
#   delay_group on time / late 1-3 / 4-7 / 8-14 / 15+ days
df$late         <- as.integer(df$days_late > 0)
df$late_days    <- pmin(pmax(df$days_late, 0), 30)
df$early_days   <- pmin(pmax(-df$days_late, 0), 30)
df$delay_group  <- cut(df$days_late, breaks = c(-Inf, 0, 3, 7, 14, Inf),
                       labels = c("on_time", "late_1_3", "late_4_7", "late_8_14", "late_15plus"))
df$multi_seller <- as.integer(df$n_sellers > 1)
df$multi_item   <- as.integer(df$n_items > 1)

# 15 largest categories, the rest pooled into "other"; the largest is the baseline
top_cats    <- names(sort(table(df$main_category), decreasing = TRUE))[1:15]
df$category <- ifelse(df$main_category %in% top_cats, df$main_category, "other")
df$category <- relevel(factor(df$category), ref = top_cats[1])
df$customer_state <- factor(df$customer_state)

# ---- Models ------------------------------------------------------------------
# m0       : controls only
# m_hinge  : + jump when late + linear slope per late day   (first attempt)
# m_spline : + natural cubic spline in late days             (shape of the effect)
# m_bucket : + delay groups                                  (interpretable odds ratios)
# m_state  : m_bucket + customer state fixed effects         (robustness)
# m_naive  : delay groups only, no controls                  (what the bar chart shows)
# Every delay model also has a linear term for days early.
library(splines)
m0 <- glm(negative_review ~ log2(order_value) + log2(distance_km + 1) + promised_days +
            multi_item + multi_seller + category,
          family = binomial, data = df)
m_hinge  <- update(m0, . ~ . + late + late_days + early_days)
m_spline <- update(m0, . ~ . + ns(late_days, knots = c(3, 7, 14), Boundary.knots = c(0, 30)) +
                     early_days)
m_bucket <- update(m0, . ~ . + delay_group + early_days)
m_state  <- update(m_bucket, . ~ . + customer_state)
m_naive  <- glm(negative_review ~ delay_group + early_days, family = binomial, data = df)

lr_test <- anova(m0, m_bucket, test = "Chisq")
print(lr_test)

odds_ratios <- function(model) {
  est <- coef(summary(model))
  ci  <- confint.default(model)          # Wald intervals
  out <- data.frame(term       = rownames(est),
                    odds_ratio = exp(est[, "Estimate"]),
                    ci_low     = exp(ci[, 1]),
                    ci_high    = exp(ci[, 2]),
                    p_value    = est[, "Pr(>|z|)"],
                    row.names  = NULL)
  out[out$term != "(Intercept)", ]
}
or_main <- odds_ratios(m_bucket)
save_table(or_main, "07_model_odds_ratios")

delay_terms <- c(paste0("delay_group", levels(df$delay_group)[-1]), "early_days")
robust <- data.frame(term       = delay_terms,
                     naive      = exp(coef(m_naive)[delay_terms]),
                     main_model = exp(coef(m_bucket)[delay_terms]),
                     with_state = exp(coef(m_state)[delay_terms]),
                     row.names  = NULL)
save_table(robust, "08_model_robustness")
print(robust)

# Discrimination: AUC via the Mann-Whitney statistic (no extra package)
auc <- function(y, p) {
  r <- rank(p); n1 <- sum(y == 1); n0 <- sum(y == 0)
  (sum(r[y == 1]) - n1 * (n1 + 1) / 2) / (n1 * n0)
}
models <- list(`controls only`         = m0,
               `+ delay, hinge`        = m_hinge,
               `+ delay, spline`       = m_spline,
               `+ delay, groups`       = m_bucket,
               `+ delay groups + state` = m_state)
fit_stats <- data.frame(model = names(models),
                        AIC   = sapply(models, AIC),
                        AUC   = sapply(models, function(m) auc(df$negative_review, fitted(m))),
                        row.names = NULL)
save_table(fit_stats, "09_model_fit")
print(fit_stats)

# ---- Average adjusted predictions ------------------------------------------------
# For each value d of days_late: give EVERY order in the sample that delay,
# keep its own price, distance, category..., and average the predicted
# probabilities. This is the effect of the delay "net of" the controls.
# Both the hinge (first attempt) and the spline model are drawn, to show
# why the hinge was replaced.
grid <- -15:30
avg_prediction <- function(model, d) {
  nd <- df
  nd$late        <- as.integer(d > 0)
  nd$late_days   <- min(max(d, 0), 30)
  nd$early_days  <- min(max(-d, 0), 30)
  mean(predict(model, newdata = nd, type = "response"))
}
pred <- data.frame(days_late = grid,
                   spline = sapply(grid, function(d) avg_prediction(m_spline, d)),
                   hinge  = sapply(grid, function(d) avg_prediction(m_hinge, d)))
in_range <- subset(df, days_late >= -15 & days_late <= 30)
observed <- aggregate(negative_review ~ days_late, data = in_range, FUN = mean)
names(observed)[2] <- "observed"
counts <- aggregate(order_id ~ days_late, data = in_range, FUN = length)
names(counts)[2] <- "n_orders"
curve <- merge(merge(pred, observed, all.x = TRUE), counts, all.x = TRUE)
save_table(curve, "10_predicted_by_delay")

# Shown up to 20 days late: beyond three weeks there are only a few
# hundred orders and the curve is no longer well estimated
p <- ggplot(subset(curve, days_late <= 20), aes(days_late)) +
  annotate("rect", xmin = 0.5, xmax = 20.5, ymin = -Inf, ymax = Inf,
           fill = COL_ACCENT, alpha = 0.06) +
  geom_vline(xintercept = 0.5, colour = COL_MUTED, linetype = "dashed", linewidth = 0.4) +
  geom_point(aes(y = observed, size = n_orders), colour = COL_MUTED, alpha = 0.6) +
  geom_line(aes(y = spline), colour = COL_ACCENT, linewidth = 1.1) +
  annotate("text", x = 1.5, y = 0.97, label = "Late", hjust = 0,
           colour = "#52514e", size = 3.8) +
  annotate("text", x = -0.5, y = 0.97, label = "Early / on time", hjust = 1,
           colour = "#52514e", size = 3.8) +
  scale_y_continuous(labels = percent, limits = c(0, 1)) +
  scale_size_area(max_size = 5, guide = "none") +
  labs(title = "Probability of a negative review vs delivery delay",
       subtitle = paste("Line: logistic model with a spline in late days, average adjusted prediction",
                        "(controls: price,\ndistance, promised time, items, sellers, category).",
                        "Points: observed share, sized by number of orders."),
       x = "Days between actual and promised delivery (negative = early)", y = NULL,
       caption = "Delivered orders with a review, up to 20 days late. Source: Olist Brazilian E-commerce dataset.") +
  theme_portfolio()
save_plot(p, "06_model_predicted_probability")

# Model-checking chart: hinge vs spline against the observed shares
p <- ggplot(subset(curve, days_late >= -5 & days_late <= 20), aes(days_late)) +
  geom_point(aes(y = observed, size = n_orders), colour = COL_MUTED, alpha = 0.6) +
  geom_line(aes(y = hinge,  colour = "Hinge: jump + linear slope"), linewidth = 1) +
  geom_line(aes(y = spline, colour = "Natural spline (final)"), linewidth = 1) +
  scale_colour_manual(values = c("Hinge: jump + linear slope" = COL_MAIN,
                                 "Natural spline (final)" = COL_ACCENT), name = NULL) +
  scale_y_continuous(labels = percent, limits = c(0, 1)) +
  scale_size_area(max_size = 5, guide = "none") +
  labs(title = "Model check: how should the delay enter the model?",
       subtitle = "The hinge forces a jump on day 1; the data show a ramp over the first week",
       x = "Days between actual and promised delivery", y = "P(negative review)",
       caption = "Points: observed share of negative reviews.") +
  theme_portfolio() +
  theme(legend.position = "top", legend.justification = "left")
save_plot(p, "08_model_check_hinge_vs_spline")

# ---- Odds ratio plot (delay groups + order characteristics) ------------------
labels <- c(delay_grouplate_1_3 = "Late 1-3 days (vs on time)",
            delay_grouplate_4_7 = "Late 4-7 days",
            delay_grouplate_8_14 = "Late 8-14 days",
            delay_grouplate_15plus = "Late 15+ days",
            early_days = "Each day early",
            multi_seller = "Order from 2+ sellers",
            multi_item = "Order with 2+ items",
            promised_days = "Each promised day",
            `log2(order_value)` = "Order value doubles",
            `log2(distance_km + 1)` = "Distance doubles")
or_plot <- subset(or_main, term %in% names(labels))
or_plot$label <- factor(labels[or_plot$term], levels = rev(labels))
p <- ggplot(or_plot, aes(odds_ratio, label)) +
  geom_vline(xintercept = 1, colour = COL_MUTED, linewidth = 0.4) +
  geom_errorbar(aes(xmin = ci_low, xmax = ci_high), width = 0.2, colour = COL_MAIN,
                orientation = "y") +
  geom_point(colour = COL_MAIN, size = 2.8) +
  geom_text(aes(label = sprintf("%.2f", odds_ratio)), vjust = -1, colour = "#52514e", size = 3.3) +
  scale_x_log10(breaks = c(0.5, 1, 2, 5, 10, 20, 50)) +
  labs(title = "What raises the odds of a negative review?",
       subtitle = "Odds ratios from the logistic model with 95% confidence intervals (log scale; category effects not shown)",
       x = "Odds ratio (1 = no effect)", y = NULL,
       caption = "Source: Olist Brazilian E-commerce dataset.") +
  theme_portfolio() +
  theme(panel.grid.major.y = element_blank())
save_plot(p, "07_model_odds_ratios", height = 5.5)

# Objects reused by R/04_key_findings.R
saveRDS(list(n = nrow(df), base_rate = mean(df$negative_review),
             pct_late = mean(df$late), or = or_main, robust = robust,
             fit = fit_stats, curve = curve,
             lr_stat = lr_test$Deviance[2], lr_df = lr_test$Df[2]),
        file.path("output", "model_summary.rds"))
