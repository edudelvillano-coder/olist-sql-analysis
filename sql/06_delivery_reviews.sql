-- =====================================================================
-- 06_delivery_reviews.sql
-- Q3. Do late deliveries make reviews worse? (descriptive view)
-- days_late = actual delivery date - estimated delivery date shown to
-- the customer at purchase (negative = early). Negative review = 1-2 stars.
-- A few orders have more than one review: the most recent one is kept.
-- Techniques: QUALIFY + ROW_NUMBER for de-duplication, CASE bucketing,
-- share of total with SUM(COUNT(*)) OVER ().
-- =====================================================================

WITH review_per_order AS (
    SELECT order_id, review_score
    FROM reviews
    QUALIFY ROW_NUMBER() OVER (PARTITION BY order_id
                               ORDER BY review_answer_timestamp DESC) = 1
),
delivered AS (
    SELECT order_id,
           DATE_DIFF('day',
                     CAST(order_estimated_delivery_date AS DATE),
                     CAST(order_delivered_customer_date AS DATE)) AS days_late
    FROM orders
    WHERE order_status = 'delivered'
      AND order_delivered_customer_date IS NOT NULL
),
bucketed AS (
    SELECT d.days_late,
           r.review_score,
           CASE WHEN d.days_late <= -7 THEN 1
                WHEN d.days_late <=  0 THEN 2
                WHEN d.days_late <=  3 THEN 3
                WHEN d.days_late <=  7 THEN 4
                WHEN d.days_late <= 14 THEN 5
                ELSE 6
           END AS bucket_order
    FROM delivered d
    JOIN review_per_order r ON r.order_id = d.order_id
)
SELECT bucket_order,
       CASE bucket_order
            WHEN 1 THEN 'Early, 7+ days'
            WHEN 2 THEN 'On time (0-6 days early)'
            WHEN 3 THEN 'Late 1-3 days'
            WHEN 4 THEN 'Late 4-7 days'
            WHEN 5 THEN 'Late 8-14 days'
            ELSE        'Late 15+ days'
       END                                                              AS delay_bucket,
       COUNT(*)                                                         AS n_orders,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)               AS pct_of_orders,
       ROUND(AVG(review_score), 2)                                      AS avg_score,
       ROUND(100.0 * AVG(CASE WHEN review_score <= 2 THEN 1 ELSE 0 END), 1) AS pct_negative,
       ROUND(100.0 * AVG(CASE WHEN review_score  = 5 THEN 1 ELSE 0 END), 1) AS pct_five_stars
FROM bucketed
GROUP BY bucket_order
ORDER BY bucket_order;
