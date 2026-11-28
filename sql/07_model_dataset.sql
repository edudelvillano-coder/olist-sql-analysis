-- =====================================================================
-- 07_model_dataset.sql
-- Q3. One row per delivered, reviewed order with the variables used in
-- the logistic model (fitted in R/03_model.R):
--   negative_review  1 if score <= 2
--   days_late        delivery date - estimated date (negative = early)
--   promised_days    estimated date - purchase date (what was promised)
--   order_value      sum of item prices
--   freight_value    sum of freight
--   n_items, n_sellers
--   distance_km      great-circle distance customer <-> seller (haversine);
--                    max over sellers when an order has more than one
--   main_category    category of the most expensive item
-- Techniques: 6-table join, haversine formula in SQL, QUALIFY for
-- "top-1 per group", multi-level aggregation.
-- =====================================================================

WITH review_per_order AS (
    SELECT order_id, review_score
    FROM reviews
    QUALIFY ROW_NUMBER() OVER (PARTITION BY order_id
                               ORDER BY review_answer_timestamp DESC) = 1
),
items AS (
    SELECT oi.order_id,
           oi.price,
           oi.freight_value,
           oi.seller_id,
           p.category,
           s.seller_zip_code_prefix AS seller_zip
    FROM order_items oi
    JOIN products_en p ON p.product_id = oi.product_id
    JOIN sellers s     ON s.seller_id  = oi.seller_id
),
main_category AS (
    SELECT order_id, category
    FROM items
    QUALIFY ROW_NUMBER() OVER (PARTITION BY order_id
                               ORDER BY price DESC, category) = 1
),
item_distance AS (
    SELECT i.order_id,
           i.price,
           i.freight_value,
           i.seller_id,
           2 * 6371 * ASIN(SQRT(
                 POWER(SIN(RADIANS(zs.lat - zc.lat) / 2), 2)
               + COS(RADIANS(zc.lat)) * COS(RADIANS(zs.lat))
               * POWER(SIN(RADIANS(zs.lng - zc.lng) / 2), 2)
           )) AS km
    FROM items i
    JOIN orders o          ON o.order_id    = i.order_id
    JOIN customers c       ON c.customer_id = o.customer_id
    LEFT JOIN zip_coords zc ON zc.zip = c.customer_zip_code_prefix
    LEFT JOIN zip_coords zs ON zs.zip = i.seller_zip
),
order_agg AS (
    SELECT order_id,
           SUM(price)                AS order_value,
           SUM(freight_value)        AS freight_value,
           COUNT(*)                  AS n_items,
           COUNT(DISTINCT seller_id) AS n_sellers,
           MAX(km)                   AS distance_km
    FROM item_distance
    GROUP BY order_id
)
SELECT o.order_id,
       CASE WHEN r.review_score <= 2 THEN 1 ELSE 0 END                  AS negative_review,
       r.review_score,
       DATE_DIFF('day', CAST(o.order_estimated_delivery_date AS DATE),
                        CAST(o.order_delivered_customer_date AS DATE))  AS days_late,
       DATE_DIFF('day', CAST(o.order_purchase_timestamp AS DATE),
                        CAST(o.order_estimated_delivery_date AS DATE))  AS promised_days,
       a.order_value,
       a.freight_value,
       a.n_items,
       a.n_sellers,
       a.distance_km,
       m.category                                                       AS main_category,
       c.customer_state,
       CAST(DATE_TRUNC('month', o.order_purchase_timestamp) AS DATE)    AS purchase_month
FROM orders o
JOIN review_per_order r ON r.order_id    = o.order_id
JOIN order_agg a        ON a.order_id    = o.order_id
JOIN main_category m    ON m.order_id    = o.order_id
JOIN customers c        ON c.customer_id = o.customer_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL;
