-- =====================================================================
-- 00_load.sql
-- Loads the 9 Olist CSV files into DuckDB tables and builds two helpers:
--   * zip_coords  : one (lat, lng) point per zip-code prefix
--   * products_en : products with the category name translated to English
-- Paths are relative to the project root (open the .Rproj in RStudio).
-- Zip-code prefixes are read as text so that leading zeros are kept.
-- =====================================================================

CREATE OR REPLACE TABLE orders AS
SELECT * FROM read_csv('data/raw/olist_orders_dataset.csv', header = true);

CREATE OR REPLACE TABLE customers AS
SELECT * FROM read_csv('data/raw/olist_customers_dataset.csv', header = true,
                       types = {'customer_zip_code_prefix': 'VARCHAR'});

CREATE OR REPLACE TABLE order_items AS
SELECT * FROM read_csv('data/raw/olist_order_items_dataset.csv', header = true);

CREATE OR REPLACE TABLE payments AS
SELECT * FROM read_csv('data/raw/olist_order_payments_dataset.csv', header = true);

-- Review comments contain line breaks inside quoted fields
CREATE OR REPLACE TABLE reviews AS
SELECT * FROM read_csv('data/raw/olist_order_reviews_dataset.csv', header = true,
                       quote = '"', escape = '"');

CREATE OR REPLACE TABLE products AS
SELECT * FROM read_csv('data/raw/olist_products_dataset.csv', header = true);

CREATE OR REPLACE TABLE sellers AS
SELECT * FROM read_csv('data/raw/olist_sellers_dataset.csv', header = true,
                       types = {'seller_zip_code_prefix': 'VARCHAR'});

CREATE OR REPLACE TABLE geolocation AS
SELECT * FROM read_csv('data/raw/olist_geolocation_dataset.csv', header = true,
                       types = {'geolocation_zip_code_prefix': 'VARCHAR'});

CREATE OR REPLACE TABLE category_translation AS
SELECT * FROM read_csv('data/raw/product_category_name_translation.csv', header = true);

-- One coordinate per zip prefix: the geolocation table has ~1M rows with
-- many points per prefix (and some outliers outside Brazil, removed here).
CREATE OR REPLACE TABLE zip_coords AS
SELECT geolocation_zip_code_prefix AS zip,
       AVG(geolocation_lat)        AS lat,
       AVG(geolocation_lng)        AS lng
FROM geolocation
WHERE geolocation_lat BETWEEN -34 AND 6
  AND geolocation_lng BETWEEN -74 AND -34
GROUP BY geolocation_zip_code_prefix;

-- Two categories are missing from the translation file: keep the Portuguese name
CREATE OR REPLACE VIEW products_en AS
SELECT p.*,
       COALESCE(t.product_category_name_english,
                p.product_category_name,
                'unknown') AS category
FROM products p
LEFT JOIN category_translation t
       ON p.product_category_name = t.product_category_name;
