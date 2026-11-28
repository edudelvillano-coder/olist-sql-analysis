-- =====================================================================
-- 00_checks.sql
-- Row counts per table, compared in R with the counts published on Kaggle.
-- A mismatch (especially on reviews) means a CSV was not parsed correctly.
-- =====================================================================

SELECT 'orders'               AS table_name, COUNT(*) AS n_rows FROM orders
UNION ALL SELECT 'customers',            COUNT(*) FROM customers
UNION ALL SELECT 'order_items',          COUNT(*) FROM order_items
UNION ALL SELECT 'payments',             COUNT(*) FROM payments
UNION ALL SELECT 'reviews',              COUNT(*) FROM reviews
UNION ALL SELECT 'products',             COUNT(*) FROM products
UNION ALL SELECT 'sellers',              COUNT(*) FROM sellers
UNION ALL SELECT 'geolocation',          COUNT(*) FROM geolocation
UNION ALL SELECT 'category_translation', COUNT(*) FROM category_translation;
