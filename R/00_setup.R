# Install the (few) packages the project needs. Run once.
pkgs <- c("DBI", "duckdb", "ggplot2", "scales")
missing <- pkgs[!vapply(pkgs, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing) > 0) install.packages(missing)
message("Packages ready: ", paste(pkgs, collapse = ", "))
