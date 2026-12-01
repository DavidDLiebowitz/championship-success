# Which hand entries need a recovered source? (audit response, item 4)
# An entry can matter for the estimates only through the round (cell) it belongs to: it can move the cutoff, the
# running variable or the treatment status of the first-heat athletes in that round. The screen asks whether the round
# holds any estimation observation (primary or secondary sample, first heat, one observation per athlete, four seasons of
# follow-up) within twice the primary MSE-optimal bandwidth of its cutoff. Entries in other rounds cannot move any
# observation that receives kernel weight. (A full rebuild without each entry, about 7 minutes apiece, was not run.)
# Output: data/verification/hand_source_screen.csv; the entries that matter and lack a source are the author's
# hand-search list.
suppressPackageStartupMessages(library(data.table))
rd <- fread("../data/clean/rd_analysis.csv", colClasses = list(character = "aa_id"))[doc_ok == 1]
est <- fread("../output/tables/rd_estimates.csv")
h <- est[label == "Primary" & outcome == "persist_h", h][1]
first_obs <- function(d) d[order(comp_date, as.IDate(date, format = "%d-%m-%Y"), round_ord, discipline)][, .SD[1], by = aa_id][annul_window == 0]
obs <- rbind(first_obs(rd[pre_final == 1 & first_heat == 1]), first_obs(rd[pre_final == 0 & first_heat == 1]))[followup_ok == 1]
near_cells <- obs[abs(x_pct) < 2 * h, unique(cell)]
V <- "../data/verification/"
rdv <- function(f) fread(paste0(V, f), colClasses = "character")
cellof <- function(d, y = "comp_year", t = "comp_type", s = "sex", e = "discipline", r = "round") paste(d[[y]], d[[t]], d[[s]], d[[e]], d[[r]], sep = "_")
weak <- function(s) is.na(s) | s == "" | grepl("^verifier|hand verification \\(verifier\\)|^hand verification$|source not stated|assumed", s)
L <- list()
add <- function(file, id, cell, src, url) L[[length(L) + 1]] <<- data.table(file = file, entry = id, cell = cell, source = src, source_url = url)
x <- rdv("hand_tiebreaks.csv"); add("hand_tiebreaks.csv", x$case, cellof(x), x$source, x$source_url)
x <- rdv("hand_recovered_marks.csv"); add("hand_recovered_marks.csv", x$name, cellof(x), x$source, x$source_url)
x <- rdv("hand_advancement_codes.csv"); add("hand_advancement_codes.csv", x$name, cellof(x), x$source, x$source_url)
x <- rdv("hand_check_round_rules.csv")[nzchar(verified_k) | nzchar(verified_q)]
add("hand_check_round_rules.csv", paste0(x$verified_k, "+", x$verified_q), cellof(x, "year", "type", "sex", "disc", "round"), x$verified_source, x$source_url)
S <- rbindlist(L)
S[, matters := cell %in% near_cells]
S[, status := fcase(!weak(source) | nzchar(source_url), "source recorded",
                    matters, "TO ADD (DL hand search)",
                    default = "not needed: cannot affect estimates (screen)")]
fwrite(S, paste0(V, "hand_source_screen.csv"))
print(S[, .N, by = .(file, status)][order(file, status)])
cat("\nhand-search list (entries that can matter and lack a source):\n"); print(S[status == "TO ADD (DL hand search)", .(file, entry, cell, source)])
