# R packages used by the pipeline (R 4.6.1). Run once before the other scripts.
pkgs <- c("data.table", "jsonlite", "stringr", "stringi", "rdrobust", "rddensity", "rdlocrand", "ggplot2", "sandwich", "lmtest", "RDHonest")
install.packages(setdiff(pkgs, rownames(installed.packages())))
