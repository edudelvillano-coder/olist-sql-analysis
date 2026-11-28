-- =====================================================================
-- 01_revenue_monthly.sql
-- Q1. How does revenue grow over time?
-- Revenue = sum of item prices (freight excluded), canceled/unavailable
-- orders excluded. The window is Jan 2017 - Aug 2018: 2016 has only a
-- handful of orders and Sep-Oct 2018 are incomplete months.
-- Techniques: CTE, join, aggregation, window functions (LAG, moving
-- average, running total).
-- =====================================================================

WITH valid_orders AS (
    SELECT order_id,
           CAST(DATE_TRUNC('month', order_purchase_timestamp) AS DATE) AS month
    FROM orders
    WHERE order_status NOT IN ('canceled', 'unavailable')
),
monthly AS (
    SELECT v.month,
           COUNT(DISTINCT v.order_id) AS orders,
           SUM(oi.price)              AS revenue,
           SUM(oi.freight_value)      AS freight
    FROM valid_orders v
    JOIN order_items oi ON oi.order_id = v.order_id
    WHERE v.month BETWEEN DATE '2017-01-01' AND DATE '2018-08-01'
    GROUP BY v.month
)
SELECT month,
       orders,
       ROUND(revenue, 2)                                         AS revenue,
       ROUND(freight, 2)                                         AS freight,
       ROUND(revenue / orders, 2)                                AS avg_order_value,
       ROUND(100 * (revenue / LAG(revenue)     OVER w - 1), 1)   AS mom_growth_pct,
       ROUND(100 * (revenue / LAG(revenue, 12) OVER w - 1), 1)   AS yoy_growth_pct,
       ROUND(AVG(revenue) OVER (ORDER BY month
                                ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2)
                                                                 AS revenue_3m_avg,
       ROUND(SUM(revenue) OVER (ORDER BY month
                                ROWS UNBOUNDED PRECEDING), 2)    AS cumulative_revenue
FROM monthly
WINDOW w AS (ORDER BY month)
ORDER BY month;
