# Shared helpers: database connection, running .sql files, chart theme.

suppressPackageStartupMessages({
  library(DBI)
  library(duckdb)
  library(ggplot2)
  library(scales)
})

DB_PATH <- "olist.duckdb"

connect_db <- function(read_only = FALSE) {
  dbConnect(duckdb::duckdb(), dbdir = DB_PATH, read_only = read_only)
}

# Read a .sql file and return its statements (comments removed, split on ';').
# The project's SQL files never use ';' or '--' inside string literals.
read_sql_statements <- function(path) {
  lines <- readLines(path, warn = FALSE, encoding = "UTF-8")
  lines <- sub("--.*$", "", lines)
  sql   <- paste(lines, collapse = "\n")
  stmts <- trimws(strsplit(sql, ";", fixed = TRUE)[[1]])
  stmts[nzchar(stmts)]
}

# Run every statement of a file (DDL such as 00_load.sql)
execute_sql_file <- function(con, path) {
  for (s in read_sql_statements(path)) dbExecute(con, s)
  invisible(TRUE)
}

# Run a file that contains a single SELECT and return a data.frame
query_sql_file <- function(con, path) {
  stmts <- read_sql_statements(path)
  stopifnot(length(stmts) == 1)
  dbGetQuery(con, stmts)
}

save_table <- function(df, name) {
  write.csv(df, file.path("output", "tables", paste0(name, ".csv")), row.names = FALSE)
}

save_plot <- function(p, name, width = 9, height = 5.5) {
  ggsave(file.path("output", "figures", paste0(name, ".png")), p,
         width = width, height = height, dpi = 150, bg = "#fcfcfb")
}

# ---- Chart style ------------------------------------------------------------
COL_MAIN   <- "#2a78d6"   # blue: the main series
COL_ACCENT <- "#eb6834"   # orange: highlight (late deliveries)
COL_MUTED  <- "#898781"   # gray: secondary / reference elements
SEQ_BLUES  <- c("#cde2fb", "#86b6ef", "#3987e5", "#1c5cab", "#0d366b")

theme_portfolio <- function() {
  theme_minimal(base_size = 12) +
    theme(
      plot.title         = element_text(face = "bold", colour = "#0b0b0b", size = 14),
      plot.subtitle      = element_text(colour = "#52514e", margin = margin(b = 10)),
      plot.caption       = element_text(colour = "#898781", size = 9, hjust = 0),
      axis.text          = element_text(colour = "#52514e"),
      axis.title         = element_text(colour = "#52514e"),
      panel.grid.major   = element_line(colour = "#e1e0d9", linewidth = 0.3),
      panel.grid.minor   = element_blank(),
      plot.background    = element_rect(fill = "#fcfcfb", colour = NA),
      plot.title.position = "plot",
      plot.caption.position = "plot"
    )
}

brl <- label_dollar(prefix = "R$ ", big.mark = ",", accuracy = 1)
brl_m <- label_dollar(prefix = "R$ ", suffix = "M", scale = 1e-6, accuracy = 0.01)

# English month labels whatever the computer's locale ("Jan\n2017")
month_label <- function(x) paste0(month.abb[as.integer(format(x, "%m"))], "\n", format(x, "%Y"))
