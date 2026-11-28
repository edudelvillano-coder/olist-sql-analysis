-- =====================================================================
-- 04_cohort_retention.sql
-- Q2. How many customers come back after their first order?
-- Cohort = month of a customer's first purchase. For each cohort and
-- each month after it, the share of customers who placed another order.
-- NOTE: customer_id is generated per order in Olist; the real person
-- is customer_unique_id.
-- Techniques: chained CTEs, MIN() per group, DATE_DIFF, self-join logic.
-- =====================================================================

WITH customer_orders AS (
    SELECT c.customer_unique_id,
           o.order_id,
           CAST(DATE_TRUNC('month', o.order_purchase_timestamp) AS DATE) AS order_month
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
),
first_purchase AS (
    SELECT customer_unique_id,
           MIN(order_month) AS cohort_month
    FROM customer_orders
    GROUP BY customer_unique_id
),
activity AS (
    SELECT DISTINCT
           co.customer_unique_id,
           f.cohort_month,
           DATE_DIFF('month', f.cohort_month, co.order_month) AS month_number
    FROM customer_orders co
    JOIN first_purchase f ON f.customer_unique_id = co.customer_unique_id
),
cohort_size AS (
    SELECT cohort_month, COUNT(*) AS cohort_customers
    FROM first_purchase
    GROUP BY cohort_month
)
SELECT a.cohort_month,
       s.cohort_customers,
       a.month_number,
       COUNT(DISTINCT a.customer_unique_id)                                  AS active_customers,
       ROUND(100.0 * COUNT(DISTINCT a.customer_unique_id) / s.cohort_customers, 2) AS retention_pct
FROM activity a
JOIN cohort_size s ON s.cohort_month = a.cohort_month
-- Aug 2018 is the last complete month, so the Aug 2018 cohort has no
-- observable month 1 and is left out
WHERE a.cohort_month BETWEEN DATE '2017-01-01' AND DATE '2018-07-01'
GROUP BY a.cohort_month, s.cohort_customers, a.month_number
ORDER BY a.cohort_month, a.month_number;
