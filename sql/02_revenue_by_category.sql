-- =====================================================================
-- 02_revenue_by_category.sql
-- Q1. Which product categories drive revenue? (Jan 2017 - Aug 2018)
-- Ranking, share of total and cumulative share (Pareto view).
-- Techniques: 3-table join, aggregation, RANK, SUM() OVER ().
-- =====================================================================

WITH category_revenue AS (
    SELECT p.category,
           COUNT(DISTINCT oi.order_id) AS orders,
           SUM(oi.price)               AS revenue
    FROM order_items oi
    JOIN orders o       ON o.order_id   = oi.order_id
    JOIN products_en p  ON p.product_id = oi.product_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
      AND o.order_purchase_timestamp >= TIMESTAMP '2017-01-01'
      AND o.order_purchase_timestamp <  TIMESTAMP '2018-09-01'
    GROUP BY p.category
)
SELECT category,
       orders,
       ROUND(revenue, 2)                                  AS revenue,
       RANK() OVER (ORDER BY revenue DESC)                AS revenue_rank,
       ROUND(100 * revenue / SUM(revenue) OVER (), 2)     AS share_pct,
       ROUND(100 * SUM(revenue) OVER (ORDER BY revenue DESC
                                      ROWS UNBOUNDED PRECEDING)
                 / SUM(revenue) OVER (), 2)               AS cumulative_share_pct
FROM category_revenue
ORDER BY revenue DESC;
