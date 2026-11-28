-- =====================================================================
-- 05_repeat_customers.sql
-- Q2. Overall repeat-purchase rate and time to the second order.
-- Some customers place two orders on the same day (often one basket split
-- by seller), so the rate is also shown counting distinct purchase days.
-- Techniques: ROW_NUMBER and LEAD partitioned by customer, conditional
-- aggregation, MEDIAN.
-- =====================================================================

WITH customer_orders AS (
    SELECT c.customer_unique_id,
           o.order_id,
           o.order_purchase_timestamp AS ts
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
),
ranked AS (
    SELECT customer_unique_id,
           ts,
           ROW_NUMBER() OVER (PARTITION BY customer_unique_id ORDER BY ts) AS order_seq,
           LEAD(ts)     OVER (PARTITION BY customer_unique_id ORDER BY ts) AS next_ts
    FROM customer_orders
),
per_customer AS (
    SELECT customer_unique_id,
           COUNT(*)                                   AS n_orders,
           COUNT(DISTINCT CAST(ts AS DATE))           AS n_purchase_days,
           MAX(CASE WHEN order_seq = 1
                    THEN DATE_DIFF('day', CAST(ts AS DATE), CAST(next_ts AS DATE))
               END)                                   AS days_to_second_order
    FROM ranked
    GROUP BY customer_unique_id
)
SELECT COUNT(*)                                                         AS customers,
       SUM(CASE WHEN n_orders >= 2 THEN 1 ELSE 0 END)                   AS repeat_customers,
       ROUND(100.0 * AVG(CASE WHEN n_orders >= 2 THEN 1 ELSE 0 END), 2) AS repeat_rate_pct,
       ROUND(100.0 * AVG(CASE WHEN n_purchase_days >= 2 THEN 1 ELSE 0 END), 2)
                                                                        AS repeat_rate_distinct_days_pct,
       MEDIAN(days_to_second_order) FILTER (WHERE days_to_second_order > 0)
                                                                        AS median_days_to_second_order,
       ROUND(100.0 * AVG(CASE WHEN days_to_second_order BETWEEN 1 AND 90 THEN 1 ELSE 0 END), 2)
                                                                        AS repurchase_within_90d_pct
FROM per_customer;
