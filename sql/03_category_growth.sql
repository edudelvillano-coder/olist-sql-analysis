-- =====================================================================
-- 03_category_growth.sql
-- Q1. Which categories drive the GROWTH of revenue?
-- Compares the same months (Jan-Aug) in 2017 and 2018, so seasonality
-- does not bias the comparison, and computes each category's
-- contribution to the total year-over-year increase.
-- Techniques: conditional aggregation (FILTER), NULLIF, SUM() OVER ().
-- =====================================================================

WITH base AS (
    SELECT p.category,
           YEAR(o.order_purchase_timestamp) AS yr,
           oi.price
    FROM order_items oi
    JOIN orders o      ON o.order_id   = oi.order_id
    JOIN products_en p ON p.product_id = oi.product_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
      AND YEAR(o.order_purchase_timestamp)  IN (2017, 2018)
      AND MONTH(o.order_purchase_timestamp) BETWEEN 1 AND 8
),
by_year AS (
    SELECT category,
           COALESCE(SUM(price) FILTER (WHERE yr = 2017), 0) AS rev_2017,
           COALESCE(SUM(price) FILTER (WHERE yr = 2018), 0) AS rev_2018
    FROM base
    GROUP BY category
)
SELECT category,
       ROUND(rev_2017, 2)                                        AS rev_2017_jan_aug,
       ROUND(rev_2018, 2)                                        AS rev_2018_jan_aug,
       ROUND(rev_2018 - rev_2017, 2)                             AS abs_growth,
       ROUND(100 * (rev_2018 / NULLIF(rev_2017, 0) - 1), 1)      AS growth_pct,
       ROUND(100 * (rev_2018 - rev_2017)
                 / SUM(rev_2018 - rev_2017) OVER (), 1)          AS contribution_to_growth_pct
FROM by_year
ORDER BY abs_growth DESC;
