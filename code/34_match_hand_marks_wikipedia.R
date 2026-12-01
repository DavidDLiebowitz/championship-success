# For hand-recovered marks and hand tiebreaks whose source was logged only as "verifier", look for the same athlete,
# round and mark among the cached Wikipedia rows (17_parse_wikipedia_rows.js, including struck-through rows). A match
# records the cached Wikipedia event page as the source. Updates hand_source_screen.csv.
suppressPackageStartupMessages(library(data.table)); library(stringi)
V <- "../data/verification/"
nm <- function(s) { s <- tolower(stri_trans_general(s, "Latin-ASCII")); gsub("[^a-z]", "", s) }
fam <- function(n) { t <- strsplit(n, " ")[[1]]; u <- t[t == toupper(t) & grepl("[A-Z]", t)]; nm(if (length(u)) u[length(u)] else t[length(t)]) }
wp <- fread("../data/clean/wikipedia_rows_full.csv", colClasses = "character")
wp[, `:=`(cell = paste(year, type, sex, disc, round, sep = "_"), fn = vapply(name, function(x) nm(tail(strsplit(x, " ")[[1]], 1)), ""), t2 = sub("^0", "", time))]
S <- fread(paste0(V, "hand_source_screen.csv"), colClasses = "character")
hm <- fread(paste0(V, "hand_recovered_marks.csv"), colClasses = "character")
hm[, cell := paste(comp_year, comp_type, sex, discipline, round, sep = "_")]
hm[, wp_file := mapply(function(n, c, m) { x <- wp[cell == c & fn == fam(n) & (t2 == sub("^0", "", m) | time == m)]; if (nrow(x)) paste0("Wikipedia event page (cached: data/raw/wikipedia/", x$file[1], ")") else "" }, name, cell, mark)]
cat("hand-recovered marks matched to a cached Wikipedia row:", hm[nzchar(wp_file), .N], "of", nrow(hm), "\n")
S[file == "hand_recovered_marks.csv", wp := hm$wp_file[match(paste(entry, cell), hm[, paste(name, cell)])]]
S[!is.na(wp) & nzchar(wp) & status != "source recorded", `:=`(status = "source recorded", source = wp)]
S[, wp := NULL]
fwrite(S, paste0(V, "hand_source_screen.csv"))
print(S[, .N, by = status])
fwrite(S[status == "TO ADD (DL hand search)"], paste0(V, "hand_search_list.csv"))
cat("hand-search list:", S[status == "TO ADD (DL hand search)", .N], "entries -> data/verification/hand_search_list.csv\n")
