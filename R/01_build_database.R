# Load the raw CSV files into olist.duckdb and validate row counts.

source("R/helpers.R")

expected_files <- c(
  "olist_customers_dataset.csv", "olist_geolocation_dataset.csv",
  "olist_order_items_dataset.csv", "olist_order_payments_dataset.csv",
  "olist_order_reviews_dataset.csv", "olist_orders_dataset.csv",
  "olist_products_dataset.csv", "olist_sellers_dataset.csv",
  "product_category_name_translation.csv"
)
missing <- expected_files[!file.exists(file.path("data", "raw", expected_files))]
if (length(missing) > 0) {
  stop("Missing files in data/raw/: ", paste(missing, collapse = ", "),
       "\nDownload the dataset from https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce")
}

con <- connect_db()
execute_sql_file(con, "sql/00_load.sql")

# Row counts published with the dataset on Kaggle
expected_rows <- c(
  orders = 99441, customers = 99441, order_items = 112650, payments = 103886,
  reviews = 99224, products = 32951, sellers = 3095, geolocation = 1000163,
  category_translation = 71
)
counts <- query_sql_file(con, "sql/00_checks.sql")
counts$expected <- expected_rows[counts$table_name]
counts$ok <- counts$n_rows == counts$expected
print(counts, row.names = FALSE)
if (!all(counts$ok)) {
  warning("Some row counts differ from the published ones: check the CSV parsing above.")
} else {
  message("All 9 tables loaded with the expected number of rows.")
}

dbDisconnect(con, shutdown = TRUE)
