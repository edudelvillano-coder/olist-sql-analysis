# Olist E-commerce: revenue, retention and the cost of late deliveries

An end-to-end analysis of ~100,000 real orders from **Olist**, a Brazilian marketplace (2016-2018), written in **SQL on DuckDB**, with **R** used for charts, a logistic regression model and to tie everything together.

The analysis answers three questions a real e-commerce company would ask:

1. **Revenue**: how does it grow over time, and which product categories drive it?
2. **Retention**: how many customers come back after their first order? (cohort analysis)
3. **Delivery and satisfaction**: do late deliveries make reviews worse, and by how much once price, distance and product category are taken into account?

---

## Key findings

| Question | Finding |
|---|---|
| **Revenue** | R$ 13.4M of revenue in Jan 2017 - Aug 2018. Jan-Aug 2018 was **+138%** on Jan-Aug 2017, but monthly revenue stopped growing in 2018 at around R$ 0.9-1.0M. Revenue is spread across many categories: the top 10 of 74 make **62%**. |
| **Retention** | Only **3.0%** of 94,990 customers ever placed a second order (**2.2%** counting distinct purchase days). Month-1 retention is about **0.5%** in every cohort. Olist grows by acquiring new customers, not by repeat purchases. |
| **Delivery** | **9.3%** of on-time orders get a 1-2 star review, against **62.4%** of late ones. The logistic model shows the effect holds after controlling for price, distance, promised delivery time, basket and category: it builds up over the first week of delay and plateaus around 80%. Orders split across several sellers are the second-largest source of negative reviews. |

---

## 1. Revenue: fast growth in 2017, a plateau in 2018

![Monthly revenue](output/figures/01_revenue_monthly.png)

Revenue grew almost every month in 2017, from under R$ 0.15M in January to a peak of **R$ 1.0M in November 2017**, the month of Black Friday. In 2018 the business stopped growing: monthly revenue stayed between R$ 0.8M and R$ 1.0M, and the 3-month average peaked in May 2018 and declined through August. The +138% year-over-year figure for Jan-Aug is real, but it mostly reflects the ramp-up of 2017, not momentum in 2018.

![Top categories](output/figures/02_revenue_by_category.png)

There is no dominant category. The largest, health & beauty, is 9.3% of revenue; the top 3 (health & beauty, watches & gifts, bed/bath/table) are 26% and the top 10 are 62%, with a long tail of 74 categories.

![Contribution to growth](output/figures/03_category_growth.png)

Growth was broad-based, but not evenly so. **Health & beauty** and **watches & gifts** contributed 12.3% and 11.8% of the increase, more than their share of revenue (9.3% and 8.9%): these are the categories gaining weight. **Bed/bath/table**, the third largest category, contributed only 6.5% of growth against a 7.7% share, so it is losing weight.

*SQL: [`01_revenue_monthly.sql`](sql/01_revenue_monthly.sql), [`02_revenue_by_category.sql`](sql/02_revenue_by_category.sql), [`03_category_growth.sql`](sql/03_category_growth.sql)*

## 2. Retention: almost nobody comes back

![Cohort retention](output/figures/04_cohort_retention.png)

Of 94,990 customers, **2,888 (3.0%)** placed more than one order. Part of these are customers who placed two orders on the same day, often a single basket split across sellers. Counting distinct purchase days, the repeat rate falls to **2.2%**. Among those who do come back, the median time to the second order is **75 days**.

The cohort table shows the same picture from another angle: in every cohort between January 2017 and July 2018, fewer than **1%** of customers order again in any given month (typically 0.1-0.5%), and no cohort retains better than the earlier ones. Retention did not improve as the business grew.

**Implication:** Olist's growth comes entirely from acquiring new customers. With a repeat rate this low, even a small improvement (for example through post-purchase emails or targeted offers in the 2-3 months after the first order, when second orders typically happen) would add revenue at a much lower cost than acquisition.

Note: in Olist `customer_id` is generated for each order, so customers are identified by `customer_unique_id`.

*SQL: [`04_cohort_retention.sql`](sql/04_cohort_retention.sql), [`05_repeat_customers.sql`](sql/05_repeat_customers.sql)*

## 3. Late deliveries and reviews

### What the raw data shows

![Negative reviews by delay](output/figures/05_negative_by_delay.png)

At checkout every customer sees an estimated delivery date. **93% of orders arrive on or before it**, most of them more than a week early, and only about 9-11% of these get a 1-2 star review. When the order is late, the picture changes completely: 32% negative reviews at 1-3 days late, 68% at 4-7 days, and around **80% beyond a week**, with an average score of 1.7 out of 5 for orders more than 15 days late.

### Is it really the delay? A logistic regression

A chart like the one above can be misleading: late orders could also be the cheaper ones, those travelling longer distances, or those in categories whose customers are harder to please. To separate the effect of the delay from these factors, I fit a **logistic regression** (binomial GLM) on **95,348** delivered orders with a review:

$$
\text{logit}\, P(\text{negative review}_i) = \beta_0 + f(\text{days late}_i) + \beta_e\,\text{days early}_i + \gamma^\top \mathbf{x}_i
$$

- **negative review** = 1-2 stars (base rate 12.8%)
- **controls** $\mathbf{x}$: order value (log2), customer-seller distance (log2, computed in SQL with the haversine formula), delivery time promised at checkout, multi-item and multi-seller orders, product category (15 largest + "other")
- **days early** enters linearly: arriving well before the promised date helps a little

**How should the delay enter the model?** My first specification was a *hinge*: a jump on the first day of delay plus a constant slope per additional day. Comparing its predictions with the observed shares showed it was wrong: it predicted about 50% negative reviews already on day 1, while the data show about 20% on day 1, 35% on day 2 and 50% on day 3, then a plateau. The final model therefore uses a **natural cubic spline** in days late (knots at 3, 7 and 14 days) to estimate the shape of the effect, and **delay groups** (1-3, 4-7, 8-14, 15+ days) to report interpretable odds ratios. AIC confirms the choice: 59,696 for the hinge against 59,006 for the spline.

![Model check](output/figures/08_model_check_hinge_vs_spline.png)

![Predicted probability](output/figures/06_model_predicted_probability.png)

The line is an **average adjusted prediction**: every order in the sample is given the same delay, keeping its own price, distance and category, and the predicted probabilities are averaged. Net of the controls, the probability of a negative review goes from **15%** for an order delivered exactly on the promised day to **25%** at 1 day late, **51%** at 3 days, **77%** at one week and **83%** at two weeks. After about ten days it stops rising: by then most customers are already unhappy.

![Odds ratios](output/figures/07_model_odds_ratios.png)

| Odds of a negative review | Odds ratio | 95% CI |
|---|---|---|
| Late 1-3 days (vs on time) | 3.3 | 3.0 - 3.7 |
| Late 4-7 days | 15.2 | 13.5 - 17.0 |
| Late 8-14 days | 28.7 | 24.9 - 33.0 |
| Late 15+ days | 25.0 | 21.6 - 28.8 |
| Each day early | 0.96 | 0.95 - 0.96 |
| Order from 2+ sellers | 3.8 | 3.4 - 4.4 |
| Order with 2+ items | 3.1 | 2.9 - 3.2 |
| Each promised day | 1.04 | 1.04 - 1.05 |

Other results worth noting:

- The odds ratios for 8-14 and 15+ days late overlap: the damage is done within the first two weeks.
- **Orders with several items or several sellers** have roughly 3-4 times the odds of a negative review, even when they arrive on time. A likely explanation is split shipments: items arrive in separate packages, and the review is often written when only part of the order has arrived. This is an operational problem the delay alone does not capture.
- **Price and distance barely matter** once delay is accounted for (odds ratios of 1.02 and 0.95 per doubling). Customers do not punish a far-away seller; they punish a missed promise.

**Model checks**
- Likelihood-ratio test of the delay terms against the controls-only model: χ² = **11,640** on **5** df (p < 0.001).
- AUC goes from **0.606** with the controls only to **0.755** with the delay: the delay is by far the strongest predictor in the data.
- **Robustness:** adding customer-state fixed effects leaves the delay odds ratios essentially unchanged (for example 15.0 instead of 15.2 for 4-7 days late). The naive model without controls gives odds ratios about 30% larger (19.5 for 4-7 days late), so part of the raw gap is explained by the controls, but most of it is not (`output/tables/08_model_robustness.csv`).

**What this means for the business:** customers judge Olist against the date it promised. Promising three more days raises the odds of a negative review by about 13% (1.043³), while arriving 1-3 days late multiplies them by 3.3, so a slightly more conservative estimate on routes that often run late is likely to reduce negative reviews. The second lever is split shipments: notifying customers that a multi-seller order will arrive in separate packages, or delaying the review request until the last package arrives.

**Limits:** this is observational data, so the estimates are associations adjusted for the observed controls, not causal effects from an experiment. Seller and product quality, and customer expectations, are only partly observed through the category. Some reviews are written before the order arrives.

*SQL: [`06_delivery_reviews.sql`](sql/06_delivery_reviews.sql), [`07_model_dataset.sql`](sql/07_model_dataset.sql) · R: [`03_delivery_and_model.R`](R/03_delivery_and_model.R)*

---

## SQL techniques used

| Technique | Where |
|---|---|
| Multi-table joins (up to 6 tables) | `07_model_dataset.sql`, `02_revenue_by_category.sql` |
| Aggregation, conditional aggregation (`FILTER`, `CASE`) | `03_category_growth.sql`, `05_repeat_customers.sql`, `06_delivery_reviews.sql` |
| CTEs (chained) | every query; `04_cohort_retention.sql` has four |
| Window functions: `LAG`, moving average, running total | `01_revenue_monthly.sql` |
| Window functions: `RANK`, share of total, cumulative share | `02_revenue_by_category.sql` |
| `ROW_NUMBER` / `LEAD` partitioned by customer | `05_repeat_customers.sql` |
| De-duplication and top-1 per group with `QUALIFY` | `06_delivery_reviews.sql`, `07_model_dataset.sql` |
| Cohort analysis with `DATE_TRUNC` / `DATE_DIFF` | `04_cohort_retention.sql` |
| Geographic distance (haversine) in SQL | `07_model_dataset.sql` |
| Data validation (row counts vs published values) | `00_checks.sql` |

## Data

[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (Kaggle, CC BY-NC-SA 4.0): 9 related tables of orders, items, customers, sellers, products, payments, reviews and geolocation. The raw data is not included in this repository.

Analysis window: **January 2017 - August 2018**. 2016 contains only a few hundred orders and September-October 2018 are incomplete. Canceled and unavailable orders are excluded from revenue and retention. Revenue is the sum of item prices, excluding freight.

## How to reproduce

1. Download the dataset from Kaggle and unzip the 9 CSV files into `data/raw/`.
2. Open `olist-sql-analysis.Rproj` in RStudio.
3. Run `source("run_all.R")`. It installs the four packages needed (`DBI`, `duckdb`, `ggplot2`, `scales`), builds `olist.duckdb`, runs every query and writes charts to `output/figures/`, tables to `output/tables/` and a summary to `output/key_findings.md`.

```
├── sql/        # all the analysis logic, one file per question
├── R/          # loading, charts, logistic model, summary
├── output/     # figures and tables (generated)
├── data/raw/   # Olist CSV files (not versioned)
└── run_all.R
```

## Author

**Eduardo Del Villano**, Statistical and Economic Sciences, University of Milano-Bicocca · [LinkedIn](https://www.linkedin.com/in/eduardo-del-villano-08450b356/) · [Email](mailto:edudelvillano@gmail.com)
