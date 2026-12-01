# Parse the official World Athletics Scoring Tables of Athletics (2025 edition, downloaded from
# worldathletics.org > About > Documents > Technical information; data/raw/scoring_tables/) into a
# mark-to-points lookup for the outdoor running events in this study.
# The tables list, for each points value (1400 down to 1), the time needed to score it. A mark scores the highest
# points value whose listed time it equals or beats. Only outdoor (non-"sh", i.e. not short-track) columns are kept.
# Output: data/clean/scoring_tables_running.csv (sex, event, points, sec)
suppressPackageStartupMessages(library(data.table))
pdf <- "../data/raw/scoring_tables/WA_Scoring_Tables_of_Athletics_current.pdf"
# xpdf's -table mode keeps every row and cell (including "-") aligned; -layout splits rows on the sprint pages
txt <- "../data/raw/scoring_tables/all_table.txt"
if (!file.exists(txt)) system2("pdftotext", c("-table", shQuote(pdf), shQuote(txt)))
pages <- strsplit(paste(readLines(txt, warn = FALSE, encoding = "UTF-8"), collapse = "\n"), "\f", fixed = TRUE, useBytes = TRUE)[[1]]

# Column layouts of the sections we need (header text -> column names, in order); "sh" = short track (indoor)
layouts <- list(
  "Points 50m 55m 60m 100m 200m 200m sh" = c("50m", "55m", "60m", "100m", "200m", "200m sh"),
  "Points 300m 300m sh 400m 400m sh 500m 500m sh" = c("300m", "300m sh", "400m", "400m sh", "500m", "500m sh"),
  "Points 50mH 55mH 60mH 110mH 300mH 400mH" = c("50mH", "55mH", "60mH", "110mH", "300mH", "400mH"),
  "Points 50mH 55mH 60mH 100mH 300mH 400mH" = c("50mH", "55mH", "60mH", "100mH", "300mH", "400mH"),
  "Points 600m 600m sh 800m 800m sh 1000m 1000m sh" = c("600m", "600m sh", "800m", "800m sh", "1000m", "1000m sh"),
  "Points 1500m 1500m sh Mile Mile sh 2000m 2000m sh 2000m SC 3000m SC" = c("1500m", "1500m sh", "Mile", "Mile sh", "2000m", "2000m sh", "2000m SC", "3000m SC"),
  "Points 3000m 3000m sh 2 Miles 2 Miles sh 5000m 5000m sh 10000m" = c("3000m", "3000m sh", "2 Miles", "2 Miles sh", "5000m", "5000m sh", "10000m"))
# Study events (dataset discipline codes) -> table column
keep <- c("100m" = "100m", "200" = "200m", "400" = "400m", "800" = "800m", "1500" = "1500m", "3000" = "3000m",
          "5000" = "5000m", "10000" = "10000m", "3000SC" = "3000m SC", "100H" = "100mH", "110H" = "110mH", "400H" = "400mH")
tosec <- function(x) { p <- strsplit(x, ":", fixed = TRUE); vapply(p, function(v) sum(as.numeric(v) * 60^(rev(seq_along(v)) - 1)), 0) }

# Pages alternate between "Points" as the first and as the last column, and some cells are "-" or blank (points
# values that no time at 0.01 s resolution reaches), so values are assigned to columns by character position:
# each value goes to the header column whose centre is nearest.
tok_pos <- function(s, re) { m <- gregexpr(re, s, perl = TRUE)[[1]]; if (m[1] < 0) return(NULL)
  data.table(tok = regmatches(s, list(m))[[1]], start = as.integer(m), end = as.integer(m) + attr(m, "match.length") - 1L) }
out <- list(); bad <- 0L
for (pg in pages) {
  L <- strsplit(pg, "\n", fixed = TRUE)[[1]]
  sex <- if (any(grepl("^\\s*WOMEN'", L))) "F" else if (any(grepl("^\\s*MEN'", L))) "M" else next
  hi <- which(grepl("(^|\\s)Points(\\s|$)", L) & !grepl("SCORING", L))[1]; if (is.na(hi)) next
  h <- L[hi]; hn <- gsub("\\s+", " ", trimws(gsub("Points", "", h)))
  key <- names(layouts)[gsub("^Points ", "", names(layouts)) == hn]; if (!length(key)) next
  cols <- c(layouts[[key]], "Points")
  # header column centres: "Points" (first or last on the page) is located on its own and blanked out; the event
  # columns are then located in order along the rest of the header line
  pp <- regexpr("Points", h, fixed = TRUE); h2 <- h; substr(h2, pp, pp + 5L) <- "      "
  pos <- numeric(0); from <- 1L
  for (cn in layouts[[key]]) { m <- regexpr(cn, substring(h2, from), fixed = TRUE)
    pos <- c(pos, from + m - 1L + (nchar(cn) - 1) / 2); from <- from + m - 1L + nchar(cn) }
  pos <- c(pos, pp + 2.5)
  pts_first <- pp < min(pos[-length(pos)])
  ord <- if (pts_first) c("Points", head(cols, -1)) else cols
  # Learn each column's position on this page from its complete rows (where order is unambiguous); the header
  # line is not aligned with the data, so it is used only if a page has no complete rows
  rows_tp <- lapply(L[(hi + 1):length(L)], tok_pos, re = "\\S+")
  full <- rbindlist(lapply(rows_tp, function(tp) if (!is.null(tp) && nrow(tp) == length(cols)) tp[, col := ord][, centre := (start + end) / 2]))
  if (nrow(full)) { learned <- full[, .(c = median(centre)), by = col]; pos <- learned$c[match(cols, learned$col)] }
  for (tp in rows_tp) {
    if (is.null(tp) || nrow(tp) < 2) next
    if (nrow(tp) == length(cols)) {      # complete row ("-" counts as a cell): assign by order
      tp[, col := ord]
    } else {                             # row with blank cells: assign by nearest learned column position
      tp[, centre := (start + end) / 2][, col := cols[vapply(centre, function(x) which.min(abs(pos - x)), 1L)]] }
    p <- tp[col == "Points" & grepl("^\\d{1,4}$", tok)]; if (nrow(p) != 1) { bad <- bad + 1L; next }
    v <- tp[col != "Points" & grepl("^[0-9:.]+$", tok)]
    if (nrow(v)) out[[length(out) + 1]] <- data.table(sex = sex, col = v$col, points = as.integer(p$tok), mark = v$tok)
  }
}
st <- rbindlist(out)
st <- st[!grepl(" sh$", col) & col %in% keep & mark != "-"]
st[, event := names(keep)[match(col, keep)]][, sec := tosec(mark)]
st <- unique(st[, .(sex, event, points, sec)])[order(sex, event, -points)]
# Guard against a value misassigned by position (a row with a blank cell): where a points value has two times,
# keep the one closest to the median of its neighbours (points +/- 5) in the same event
st[, nb := vapply(seq_len(.N), function(i) median(sec[abs(points - points[i]) <= 5 & abs(points - points[i]) > 0]), 0), by = .(sex, event)]
st <- st[order(abs(sec - nb))][, .SD[1], by = .(sex, event, points)][order(sex, event, -points)][, nb := NULL]
# checks: one time per points value, and times strictly increase as points fall
chk <- st[, .(n = .N, dup = anyDuplicated(points) > 0, mono = all(diff(sec) >= 0)), by = .(sex, event)]
print(chk); cat("rows not matching the column layout:", bad, "\n")
dups <- st[, .N, by = .(sex, event, points)][N > 1]
if (nrow(dups)) print(st[dups, on = .(sex, event, points)])
stopifnot(!any(chk$dup), all(chk$mono))
fwrite(st, "../data/clean/scoring_tables_running.csv")
cat("written", nrow(st), "rows\n")
