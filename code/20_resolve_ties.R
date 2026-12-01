# Resolve ties at the qualifying cutoff (same time to 0.01 s) using the places the sources report.
# Rule (user decision):
#  * Tied athletes who are reported in the SAME place are treated as true ties (they stay exactly at the cutoff).
#  * Tied athletes reported in DIFFERENT places are ordered by those places (the reported places are taken as correct).
# Which places are compared:
#  * same heat: the place in the heat (WA; Wikipedia and Olympedia agree with WA in every case checked);
#  * different heats: the overall ranking of the round, from Olympedia (Olympics) or Wikipedia's ranked summary
#    table (where Wikipedia ranks the round overall). Where no source ranks the round overall, the official
#    outcome orders them: an athlete who advanced on time is taken to have been ahead of one who did not; athletes
#    with the same outcome stay tied.
#  * Hand-verified tiebreaks (data/verification/hand_tiebreaks.csv) override everything.
#  * An ordering that contradicts the official outcome (the athlete placed behind advanced, the one placed ahead did
#    not) is not applied; those athletes stay tied and are listed as conflicts.
# Output: data/verification/tie_resolutions.csv (one row per tied athlete: level 1 = ahead). 08_build_analysis.R adds
# 0.001 s per level below the first, so athletes ahead stay at the cutoff time and those behind fall just outside it.
# Run order: 08 -> 20 -> 08 (the tie groups are read from 08's audit file).
suppressMessages(library(data.table))
au <- fread("../data/clean/audit_nonautomatic.csv", colClasses = list(character = c("aa_id", "wa_id")))
w <- fread("../data/clean/wikipedia_rows_full.csv", colClasses = "character")
o <- fread("../data/clean/olympedia_rows.csv", colClasses = "character")
TB <- fread("../data/verification/hand_tiebreaks.csv", colClasses = "character")
au <- au[is.finite(cutoff) & appeal == 0]
# use the times and cutoffs before any tie ordering (08 applies the ordering from the previous run of this script)
if ("sec_untied" %in% names(au)) au[, `:=`(sec = sec_untied, cutoff = cutoff_untied)]
au[, gap := round(sec - cutoff, 4)]
z <- unique(au[gap == 0, .(cell, sec)])
g <- au[z, on = .(cell, sec), nomatch = 0][appeal == 0]
g[, grp := .GRP, by = .(cell, sec)]

norm <- function(x) tolower(gsub("[^A-Za-z ]", "", iconv(x, "UTF-8", "ASCII//TRANSLIT")))
sur <- function(n) { u <- regmatches(n, gregexpr("\\b[[:upper:]'\\-]{2,}\\b", n))[[1]]
  norm(if (length(u)) paste(u, collapse = " ") else sub(".* ", "", n)) }
tnum <- function(t) { t <- gsub("[^0-9:.]", "", fifelse(is.na(t), "", t)); sapply(strsplit(t, ":"), function(p)
  if (!length(p) || is.na(p[1]) || p[1] == "") NA_real_ else sum(as.numeric(p) * 60^(rev(seq_along(p)) - 1))) }
w[, `:=`(nn = norm(name), rk = suppressWarnings(as.integer(gsub("[^0-9]", "", rank))))]
w[, wk_overall := { h <- .SD[!is.na(rk) & heat != ""]; if (!nrow(h)) NA else any(h[, max(rk) > .N, by = heat]$V1) },
  by = .(year, type, sex, disc, round)]
o[, nn := norm(name)]
odisc <- c("100m" = "100 metres", "200" = "200 metres", "400" = "400 metres", "800" = "800 metres", "1500" = "1,500 metres",
           "5000" = "5,000 metres", "10000" = "10,000 metres", "100H" = "100 metres Hurdles", "110H" = "110 metres Hurdles",
           "400H" = "400 metres Hurdles", "3000SC" = "3,000 metres Steeplechase")
oround <- list(H = c("Round One", "Heats", "Round One (Heats)"), QF = c("Round Two", "Quarter-Finals"), SF = "Semi-Finals")
g[, sname := sapply(name, sur)]
g[, c("wk_rank", "wk_overall", "wk_time", "ol_overall", "ol_heat_pos") := {
  s <- strsplit(sname, " ")[[1]]; s <- s[nchar(s) > 2]; if (!length(s)) s <- sname
  hit <- function(nn) Reduce(`&`, lapply(s, function(q) grepl(q, nn, fixed = TRUE)))
  wround <- w[year == comp_year & type == comp_type & sex == .BY$sex & disc == discipline & round == .BY$round]
  wr <- wround[hit(nn)]
  # spelling differs between sources (e.g., Pohrebniak / Pohrebnyak): fall back to the same heat and the same time
  if (!nrow(wr) && nrow(wround)) { h0 <- as.character(heat[1]); s0 <- sec[1]; tt <- as.numeric(unlist(tnum(wround$time)))
    wr <- wround[wround$heat == h0 & !is.na(tt) & abs(tt - s0) < 0.005]; if (nrow(wr) != 1) wr <- wround[0] }
  ov <- NA_character_; hp <- NA_character_
  if (comp_type == "OG") {
    ev <- sprintf("%s, %s", odisc[discipline], ifelse(.BY$sex == "M", "Men", "Women"))
    # Olympedia titles the women's sprint hurdles "100 / 80 metres Hurdles" for 1984-1992
    ev2 <- sub("^100 metres Hurdles", "100 / 80 metres Hurdles", ev)
    oo <- o[year == comp_year & tolower(event) %in% tolower(c(ev, ev2)) & round %in% oround[[.BY$round]] & hit(nn)]
    if (nrow(oo[heat == ""])) ov <- oo[heat == ""]$pos[1]; if (nrow(oo[heat != ""])) hp <- oo[heat != ""]$pos[1] }
  list(if (nrow(wr)) wr$rank[1] else NA_character_, if (nrow(wr)) wr$wk_overall[1] else NA,
       if (nrow(wr)) wr$time[1] else NA_character_, ov, hp) }, by = .(cell, name, sex, round)]
g[, ov_rank := fifelse(!is.na(ol_overall), suppressWarnings(as.integer(gsub("[^0-9]", "", ol_overall))),
                       fifelse(wk_overall %in% TRUE, suppressWarnings(as.integer(gsub("[^0-9]", "", wk_rank))), NA_integer_))]
g[, ov_src := fcase(!is.na(ol_overall), "Olympedia overall ranking", wk_overall %in% TRUE & !is.na(wk_rank), "Wikipedia overall ranking",
                    default = NA_character_)]

# pairwise comparison: -1 = a ahead of b, 1 = b ahead, 0 = tied; with the basis used
cmp <- function(a, b) {
  if (a$heat == b$heat) return(list(sign(a$heat_place - b$heat_place), "place in heat"))
  if (!is.na(a$ov_rank) && !is.na(b$ov_rank) && a$ov_src == b$ov_src) return(list(sign(a$ov_rank - b$ov_rank), a$ov_src))
  list(sign(b$advanced - a$advanced), "official outcome (no overall ranking)")
}
out <- list()
for (k in unique(g$grp)) {
  d <- g[grp == k]; n <- nrow(d); ahead <- integer(n); basis <- character(n); conflict <- logical(n)
  for (i in seq_len(n)) for (j in seq_len(n)) if (i != j) {
    r <- cmp(d[i], d[j]); basis[i] <- paste(unique(c(basis[i][basis[i] != ""], r[[2]])), collapse = "; ")
    if (r[[1]] > 0) { ahead[i] <- ahead[i] + 1L                               # j is ahead of i
      if (d$advanced[i] == 1 && d$advanced[j] == 0) conflict[c(i, j)] <- TRUE }
  }
  d[, `:=`(level = 1L + ahead, basis = basis, conflict = conflict)]
  # if every tied athlete advanced, they shared the last time places (tie rule): a true tie whatever their places
  if (all(d$advanced == 1)) d[, `:=`(level = 1L, basis = paste(basis, "all tied athletes advanced", sep = "; "))]
  # the ordering must be consistent with the outcome: no athlete who did not advance may end up ahead of one who did
  # (this can happen when cross-heat sources tie athletes whose within-heat places differ)
  if (any(d$advanced == 1) && any(d$advanced == 0) && min(d[advanced == 0]$level) < max(d[advanced == 1]$level)) d[, conflict := TRUE]
  # hand-verified tiebreaks override
  cl <- d$cell[1]; tb <- TB[paste(comp_year, comp_type, sex, discipline, round, sep = "_") == cl]
  if (nrow(tb)) { a_who <- trimws(unlist(strsplit(tb$athlete_ahead, ";"))); b_who <- trimws(unlist(strsplit(tb$athlete_behind, ";")))
    d[, `:=`(level = fifelse(name %in% a_who, 1L, fifelse(name %in% b_who, 2L, level)), conflict = FALSE,
             basis = fifelse(name %in% c(a_who, b_who), "hand-verified tiebreak", basis))] }
  d[conflict == TRUE, level := 1L]
  out[[length(out) + 1]] <- d
}
r <- rbindlist(out)
r[, status := {
  all_tied <- uniqueN(level) == 1; nmin <- sum(level == min(level))
  fcase(conflict, "conflict: places contradict outcome (left tied)", rep(all_tied, .N), "true tie",
        level == min(level) & nmin > 1, "tied ahead", level == min(level), "ordered: ahead", default = "ordered: behind") }, by = grp]
r[, time_note := fifelse(!is.na(wk_time) & abs(tnum(wk_time) - sec) > 0.005, paste("Wikipedia time", wk_time, "differs from WA"), "")]
res <- r[, .(comp_year, comp_type, sex, discipline, round, heat, wa_place = place, heat_place, name, mark = mark_raw, advanced,
             wikipedia_rank = wk_rank, wikipedia_ranks_overall = wk_overall, olympedia_overall = ol_overall,
             olympedia_heat_place = ol_heat_pos, level, status, basis, time_note, group = grp)]
setorder(res, comp_year, comp_type, sex, discipline, round, group, level, heat)
fwrite(res, "../data/verification/tie_resolutions.csv")
cat("tied groups:", uniqueN(res$group), "; athletes:", nrow(res), "\n"); print(res[, .N, by = status])
