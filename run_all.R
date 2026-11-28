# Runs the whole analysis from the project root:
#   raw CSV -> DuckDB -> SQL queries -> tables, charts, logistic model, key findings.
# Open olist-sql-analysis.Rproj in RStudio and run: source("run_all.R")

source("R/00_setup.R")
source("R/01_build_database.R")
source("R/02_revenue_and_retention.R")
source("R/03_delivery_and_model.R")
source("R/04_key_findings.R")
message("Done. Charts in output/figures/, tables in output/tables/, summary in output/key_findings.md")
