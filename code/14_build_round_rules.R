# Build the documented competition x event x round table of advancement rules.
#
# Sources (in order of authority):
#   (1) World Athletics Championships Statistics Handbook (Doha 2019 edition), which prints the progression
#       rule for every round of every World Championships 1983-2017 ("First 3 & 5 fastest to second round").
#       Handbook rounds are linked to WA result cells by the heat winners' times (11_parse_handbook_rules.js).
#   (2) Olympedia round "Format" statements for the Olympic Games 1984-2021 (13_olympedia_rules.js).
#   (3) Wikipedia rule sentences in the round sections of each event page (12_parse_wikipedia_rules.js).
#   (4) Q/q markers in Wikipedia and Olympedia results tables (counts of automatic and time qualifiers).
#   (5) Inference from WA results (03_parse_championships.js): who appears in the next round.
# The documented rule (k_doc automatic places per heat, q_doc time-qualifier places) is taken from the most
# authoritative source available; every other source is kept for cross-checking, and disagreements are flagged.
# Output: data/clean/round_rules_documented.csv  and  output/tables/round_rules_discrepancies.csv
suppressPackageStartupMessages(library(data.table))
setwd(file.path(dirname(normalizePath(sub("--file=", "", grep("--file=", commandArgs(FALSE), value = TRUE)))), ".."))

words <- c(one=1,two=2,three=3,four=4,five=5,six=6,seven=7,eight=8,nine=9,ten=10,eleven=11,twelve=12)
tonum <- function(x) { x <- tolower(x); out <- suppressWarnings(as.numeric(x)); i <- is.na(out) & x %in% names(words); out[i] <- words[x[i]]; out }
tosec <- function(t) { p <- strsplit(t, ":", fixed = TRUE); vapply(p, function(z) if (length(z) == 2) 60*as.numeric(z[1]) + as.numeric(z[2]) else as.numeric(z[1]), 0) }

# ---------------- WA result cells ----------------
cr <- fread("data/clean/championship_results.csv", colClasses = list(character = c("aa_id","wa_id")))
cr <- cr[round != "F"]
# Solo reruns: a "heat" with a single competitor is a rerun or time trial granted after an incident (e.g., Makwala,
# 2017 WC 200m heat 8; Zagre, 2022 WC 100m hurdles heat 7). It is not a heat of the round's rule (k x heats + q) and
# the rerun result is not counted among the round's starters or advancers (Makwala's advancement is a jury decision).
cr[, n_in_heat := .N, by = .(comp_year, comp_type, sex, discipline, round, heat)]
cr[, rerun_heat := as.integer(n_in_heat == 1 & max(heat) > 1), by = .(comp_year, comp_type, sex, discipline, round)]
# special heats verified by hand (e.g., the rain repechage at Rio 2016, men's 110m hurdles, coded by WA as heat 6): not heats
# of the round rule; treated like solo reruns
if (file.exists("data/verification/hand_special_heats.csv")) {
  SH <- fread("data/verification/hand_special_heats.csv", colClasses = list(character = "discipline"))
  for (i in seq_len(nrow(SH))) cr[comp_year == SH$comp_year[i] & comp_type == SH$comp_type[i] & sex == SH$sex[i] & discipline == SH$discipline[i] & round == SH$round[i] & heat == SH$heat[i], rerun_heat := 1L]
}
cat("Solo rerun heats:\n"); print(cr[rerun_heat == 1, .(comp_year, comp_type, sex, discipline, round, heat, name, mark_raw, advanced)])
cr <- cr[rerun_heat == 0]
cells <- cr[, .(n_heats = max(heat, na.rm = TRUE), n_start = .N, n_adv = sum(advanced == 1, na.rm = TRUE),
                k_inf = first(k_auto), q_inf = first(n_timeq), next_round = first(next_round)),
            by = .(year = comp_year, type = comp_type, sex, disc = discipline, round)]
# heat winner = best WA place within the heat (WA "place" is the overall rank in the round for some championships)
cr[!is.na(place), heat_place := frank(as.numeric(place), ties.method = "min"), by = .(comp_year, comp_type, sex, discipline, round, heat)]
winners <- cr[heat_place == 1 & !is.na(sec), .(wsec = min(sec)), by = .(year = comp_year, type = comp_type, sex, disc = discipline, round, heat)]

# ---------------- (1) Handbook ----------------
hb <- fread("data/clean/rules_handbook_wc2019.csv", encoding = "UTF-8")
hb[, hb_k := tonum(sub("^(?i)first\\s+(\\w+).*$", "\\1", hb_rule, perl = TRUE))]
hb[, hb_q := fifelse(grepl("fastest", hb_rule, ignore.case = TRUE),
                     tonum(sub("^.*?(\\d+)\\s+fastest.*$", "\\1", hb_rule, perl = TRUE)), 0)]
hb[grepl("fastest", hb_rule) & is.na(hb_q), hb_q := 1]   # "First 3 & fastest loser"-type phrasing
evmap <- c("100m"="100m","200m"="200","400m"="400","800m"="800","1500m"="1500","3000m"="3000","5000m"="5000",
           "10,000m"="10000","100mH"="100H","110mH"="110H","400mH"="400H","3000mSC"="3000SC")
hb[, cand := lapply(strsplit(gsub(" ", "", ev_hdr), ","), function(e) { m <- evmap[e]; if (any(is.na(m))) NA_character_ else unname(m) })]
hb[, hb_id := .I]
hbw <- hb[winners != "", .(pair = unlist(strsplit(winners, "|", fixed = TRUE))), by = .(hb_id, sex)]
hbw[, `:=`(heat = as.integer(sub(":.*", "", pair)), hsec = tosec(sub("^\\d+:", "", pair)))]
wc_win <- winners[type == "WC" & year <= 2017]
# match heat winners' times regardless of heat numbering (the handbook and WA sometimes number heats differently);
# the score is the number of handbook heats whose winning time appears among the cell's heat winners
hbw[, hkey := round(hsec * 100)]; wc_win[, hkey := round(wsec * 100)]
m <- merge(hbw, wc_win, by = "hkey", allow.cartesian = TRUE, suffixes = c("", ".wa"))
sc <- m[, .(score = uniqueN(heat)), by = .(hb_id, hb_sex = sex, year, type, sex.wa, disc, round)]
sc <- merge(sc, hb[, .(hb_id, cand, nw = lengths(strsplit(winners, "|", fixed = TRUE)))], by = "hb_id")
# page running heads are unreliable (a "100m" page can carry 200m heats; a men's-relay head can sit over women's
# 100m results), so event and sex from the head only break ties between equally well-matched cells
sc[, in_hdr := mapply(function(d, c) !all(is.na(c)) && d %in% c, disc, cand)]
sc[, score2 := score + 0.25 * in_hdr + 0.25 * (hb_sex == sex.wa)]
sc[, best := score2 == max(score2), by = hb_id]
sc <- sc[best == TRUE][, nbest := .N, by = hb_id]
sc <- merge(sc, hb[, .(hb_id, page, hb_round, hb_rule, hb_k, hb_q)], by = "hb_id")
sc <- merge(sc, cells[, .(year, type, sex.wa = sex, disc, round, n_heats, n_adv, next_round)], by = c("year","type","sex.wa","disc","round"))
# strong link: >= 2 heat winners' times match (or the handbook round has a single heat);
# weak link: one matching heat winner, accepted only if the handbook rule reproduces the observed number of
# advancers to within one (k x heats + q), i.e., the rule is consistent with the cell it is attached to
sc[, rule_fit := between(n_adv - (hb_k * n_heats + hb_q), -1, 1)]
# the destination named in the handbook rule ("... to second round", "... to semi-finals", "... to final") must be the
# round that actually followed; otherwise the handbook round belongs to a different round of the event
sc[, hb_dest := fcase(grepl("to (the )?final", hb_rule, ignore.case = TRUE), "F", grepl("to semi", hb_rule, ignore.case = TRUE), "SF",
                      grepl("to (second round|quarter)", hb_rule, ignore.case = TRUE), "QF", grepl("to first round", hb_rule, ignore.case = TRUE), "H", default = NA_character_)]
sc[, dest_ok := is.na(hb_dest) | hb_dest == next_round]
link <- sc[nbest == 1 & dest_ok & (score >= 2 | rule_fit %in% TRUE)]
link[, hb_link := fifelse(score >= 2, "strong (>=2 heat winners' times match)", "weak (1 heat winner + rule fits advancers)")]
setnames(link, "sex.wa", "sex")
setorder(link, -score); link <- link[!duplicated(link[, .(year, type, sex, disc, round)])]
cat("Handbook rounds:", nrow(hb), "; linked to WA cells:", nrow(link), "\n")
fwrite(hb[!hb_id %in% link$hb_id, .(page, sex, ev_hdr, hb_round, hb_rule, winners)], "output/tables/handbook_rounds_unlinked.csv")

# ---------------- (2) Olympedia ----------------
ol <- if (file.exists("data/clean/rules_olympedia.csv")) fread("data/clean/rules_olympedia.csv", encoding = "UTF-8") else
  data.table(year=integer(),sex=character(),disc=character(),round=character(),ok=numeric(),oq=numeric(),o_nQ=integer(),o_nq=integer(),o_nheats=integer(),format=character(),url=character())
ol[, type := "OG"]; ol[, disc := as.character(disc)]
ol <- unique(ol, by = c("year", "sex", "disc", "round"))   # the Olympedia sport index links each event twice

# ---------------- (3) Wikipedia text; (4) Wikipedia markers ----------------
wt <- fread("data/clean/rules_wikipedia_text.csv", encoding = "UTF-8"); wt[, disc := as.character(disc)]
wr <- fread("data/clean/wikipedia_results.csv", encoding = "UTF-8")
wm <- wr[, .(w_nQ = sum(wqual == "Q", na.rm = TRUE), w_nq = sum(wqual == "q", na.rm = TRUE),
             w_nqRJ = sum(wqual %in% c("qR","qJ","QR","QJ"), na.rm = TRUE), w_rows = .N),
         by = .(year, type, sex, disc = as.character(discipline), round = wround)]
wm <- wm[w_nQ + w_nq > 0]

# ---------------- combine ----------------
R <- merge(cells, link[, .(year, type, sex, disc, round, hb_k, hb_q, hb_rule, hb_page = page, hb_link)], all.x = TRUE, by = c("year","type","sex","disc","round"))
R <- merge(R, ol[, .(year, type, sex, disc, round, ol_k = ok, ol_q = oq, ol_nQ = o_nQ, ol_nq = o_nq, ol_format = format, ol_url = url)], all.x = TRUE, by = c("year","type","sex","disc","round"))
R <- merge(R, wt[, .(year, type, sex, disc, round, wt_k = wk, wt_q = wq, wt_text = wtext)], all.x = TRUE, by = c("year","type","sex","disc","round"))
R <- merge(R, wm, all.x = TRUE, by = c("year","type","sex","disc","round"))
# marker-implied rule: k = Q per heat (rounded), q = number of q marks
R[, wm_k := fifelse(!is.na(w_nQ), round(w_nQ / n_heats), NA_real_)]
R[, wm_q := fifelse(!is.na(w_nq), as.numeric(w_nq), NA_real_)]
R[, olm_k := fifelse(!is.na(ol_nQ) & ol_nQ + ol_nq > 0, round(ol_nQ / n_heats), NA_real_)]
R[, olm_q := fifelse(!is.na(ol_nq) & ol_nQ + ol_nq > 0, as.numeric(ol_nq), NA_real_)]

# ---------------- (0) Hand verification (reliability phase) ----------------
# Rules entered by hand in data/verification/hand_check_round_rules.csv (verified_k, verified_q, verified_source)
# take precedence over every other source.
R[, `:=`(hv_k = NA_real_, hv_q = NA_real_, hv_source = NA_character_, hv_notes = NA_character_)]
hvl <- list()
if (file.exists("data/verification/hand_check_round_rules.csv")) {
  h1 <- fread("data/verification/hand_check_round_rules.csv", colClasses = "character")
  for (v in c("verified_k","verified_q","verified_source","verifier_notes")) if (!v %in% names(h1)) h1[, (v) := ""]
  hvl$file <- h1[, .(year, type, sex, disc, round, verified_k, verified_q, verified_source, verifier_notes)]
}
# fallback: entries carried in the previous build of the rules table (never lose a verifier's entry on rebuild)
if (file.exists("data/clean/round_rules_documented.csv")) {
  h2 <- fread("data/clean/round_rules_documented.csv", colClasses = "character")
  if ("hv_k" %in% names(h2)) hvl$prev <- h2[hv_k != "", .(year, type, sex, disc, round, verified_k = hv_k, verified_q = hv_q,
                                                            verified_source = hv_source, verifier_notes = hv_notes)]
}
if (length(hvl)) {
  hv <- rbindlist(hvl)[verified_k != "" & verified_q != ""]
  hv <- hv[!duplicated(hv[, .(year, type, sex, disc, round)])]   # the hand-check file takes precedence
  hv[, `:=`(year = as.integer(year), hv_k = as.numeric(verified_k), hv_q = as.numeric(verified_q))]
  R[hv, on = .(year, type, sex, disc, round), `:=`(hv_k = i.hv_k, hv_q = i.hv_q, hv_source = i.verified_source, hv_notes = i.verifier_notes)]
  cat("Hand-verified rules:", R[!is.na(hv_k), .N], "\n")
}


# ---------------- documented rule: authority + arithmetic consistency ----------------
# Candidate rules in order of authority. A candidate is "consistent" if k x heats + q reproduces the observed
# number of athletes who started the next round to within TOL (allowing for appeal advancers, ties for the last
# place, and withdrawals between rounds). The documented rule is the most authoritative consistent candidate;
# if no candidate is consistent, the most authoritative candidate is kept and the cell is flagged.
# (Consistency matters: e.g., Olympedia prints "Top 4 in each heat advanced to the final" for three-heat women's
#  sprint semi-finals from 2012 on, which would imply 12 finalists; a handful of handbook rounds are also linked to
#  the wrong cell.)
# Tolerance is asymmetric: up to 4 *extra* advancers (appeal/referee reinstatements; e.g., three qR advancers in
# several Rio 2016 distance heats and the Budapest 2023 men's 1500m), but at most 2 *fewer* (withdrawals, DQs).
TOL_LO <- -2; TOL_HI <- 4
SRC <- list(hv = c("hv_k","hv_q","Hand verification"), hb = c("hb_k","hb_q","WA Statistics Handbook"), ol = c("ol_k","ol_q","Olympedia format"),
            wt = c("wt_k","wt_q","Wikipedia rule text"), olm = c("olm_k","olm_q","Olympedia Q/q marks"),
            wm = c("wm_k","wm_q","Wikipedia Q/q marks"))
for (s in names(SRC)) {
  k <- R[[SRC[[s]][1]]]; q <- R[[SRC[[s]][2]]]
  set(R, j = paste0("fit_", s), value = !is.na(k) & !is.na(q) & between(R$n_adv - (k * R$n_heats + q), TOL_LO, TOL_HI))
}
R[, `:=`(k_doc = NA_real_, q_doc = NA_real_, doc_source = "none (WA inference only)", doc_consistent = NA)]
for (s in rev(names(SRC))) {        # reverse order so that the most authoritative source is written last
  i <- which(!is.na(R[[SRC[[s]][1]]]) & !is.na(R[[SRC[[s]][2]]]))
  R[i, `:=`(k_doc = get(SRC[[s]][1]), q_doc = get(SRC[[s]][2]), doc_source = SRC[[s]][3], doc_consistent = get(paste0("fit_", s)))]
}
for (s in rev(names(SRC))) {        # overwrite with the most authoritative *consistent* source
  i <- which(R[[paste0("fit_", s)]])
  R[i, `:=`(k_doc = get(SRC[[s]][1]), q_doc = get(SRC[[s]][2]), doc_source = SRC[[s]][3], doc_consistent = TRUE)]
}
# a hand-verified rule is final even if it does not pass the advancer check (it is then reported, not overruled)
R[!is.na(hv_k), `:=`(k_doc = hv_k, q_doc = hv_q, doc_source = "Hand verification", doc_consistent = TRUE,
                     hv_fits = fit_hv)]
cat("Hand-verified rules that do not reproduce observed advancers:", R[!is.na(hv_k) & fit_hv == FALSE, .N], "\n")
# sources that were available but overruled (inconsistent with the observed advancers or with the chosen rule)
R[, overruled := apply(R[, lapply(names(SRC), function(s) {
    k <- get(SRC[[s]][1]); q <- get(SRC[[s]][2])
    fifelse(!is.na(k) & !is.na(q) & (k != k_doc | q != q_doc), paste0(SRC[[s]][3], " (", k, "+", q, ")"), NA_character_) })],
  1, function(x) paste(na.omit(x), collapse = "; "))]
R[, n_sources := (!is.na(hv_k)) + (!is.na(hb_k)) + (!is.na(ol_k)) + (!is.na(wt_k)) + (!is.na(olm_k)) + (!is.na(wm_k))]
R[, n_agree := n_sources - lengths(regmatches(overruled, gregexpr("\\(", overruled)))]
R[, inf_agree := k_inf == k_doc & q_inf == q_doc]
R[, expected_adv := k_doc * n_heats + q_doc]
R[, adv_gap := n_adv - expected_adv]   # + : extra advancers (appeals, ties); - : withdrawals/DQs/DNS or a short heat
R[, has_timeq := fifelse(is.na(q_doc), NA_integer_, as.integer(q_doc > 0))]
R[, flag := fcase(doc_source == "none (WA inference only)", "no documentary source",
                  doc_consistent %in% FALSE, "no source consistent with observed advancers",
                  overruled != "", "a source was overruled",
                  adv_gap < 0, "fewer advancers than the rule implies",
                  default = "")]
setorder(R, year, type, sex, disc, round)
fwrite(R, "data/clean/round_rules_documented.csv")
fwrite(R[flag != "" | inf_agree %in% FALSE], "output/tables/round_rules_discrepancies.csv")
cat("Cells:", nrow(R), "\n"); print(R[, .N, by = doc_source]); print(R[, .N, by = flag])
cat("WA inference disagrees with documented rule in", R[inf_agree == FALSE, .N], "cells\n")
print(R[round != "P", .(cells = .N, with_q = sum(has_timeq == 1, na.rm = TRUE)), by = .(type)])

# ---------------- hand-verification list (reliability phase) ----------------
# Every cell without a consistent documentary rule, plus every cell in which a source was overruled, restricted to
# rounds that lead to a later round (the final excluded) and to championships used in the analysis (not Paris 2024).
# Hand-verified cells always stay in the list (with the verifier's entries), whether or not they are still flagged.
hc <- R[round != "P" & year != 2024 & next_round != "" & (flag != "" | !is.na(hv_k) | !is.na(hv_notes)),
        .(check = fifelse(!is.na(hv_k), paste0("hand verified", fifelse(hv_fits %in% FALSE, " (rule does not reproduce observed advancers)", "")), flag), year, type, sex, disc, round, next_round, n_heats, n_start, n_adv,
          documented = fifelse(is.na(k_doc), "", paste0(k_doc, "+", q_doc)), doc_source, overruled,
          handbook = fifelse(is.na(hb_k), "", paste0(hb_k, "+", hb_q, " (p.", hb_page, ")")),
          olympedia = fifelse(is.na(ol_k), "", paste0(ol_k, "+", ol_q, ": ", ol_format)),
          olympedia_marks = fifelse(is.na(olm_k), "", paste0(ol_nQ, " Q, ", ol_nq, " q")),
          wikipedia = fifelse(is.na(wt_k), "", paste0(wt_k, "+", wt_q, ": ", wt_text)),
          wikipedia_marks = fifelse(is.na(w_nQ), "", paste0(w_nQ, " Q, ", w_nq, " q")),
          wa_inferred = paste0(k_inf, "+", q_inf), ol_url,
          verified_k = fifelse(is.na(hv_k), "", as.character(hv_k)), verified_q = fifelse(is.na(hv_q), "", as.character(hv_q)),
          verified_source = fifelse(is.na(hv_source), "", hv_source), verifier_notes = fifelse(is.na(hv_notes), "", hv_notes))]
hc[, priority := fcase(grepl("does not reproduce", check), 0L, check == "no documentary source", 1L,
                       check == "no source consistent with observed advancers", 2L, grepl("^hand verified", check), 9L, default = 3L)]
setorder(hc, priority, year, type, sex, disc, round); hc[, priority := NULL]
# keep anything already entered by the verifier when the list is rebuilt
HCF <- "data/verification/hand_check_round_rules.csv"; VK <- c("year","type","sex","disc","round")
VC <- c("verified_k","verified_q","verified_source","verifier_notes")
if (file.exists(HCF)) {
  old <- fread(HCF, colClasses = "character")
  for (v in VC) if (!v %in% names(old)) old[, (v) := ""]
  old <- old[, c(VK, VC), with = FALSE]; old[, year := as.integer(year)]
  old <- old[Reduce(`|`, lapply(VC, function(v) !is.na(get(v)) & get(v) != ""))]
  # fill only cells that are still blank (entries already carried through hv_* above are never overwritten)
  if (nrow(old)) { setnames(old, VC, paste0("old_", VC)); hc <- merge(hc, old, by = VK, all.x = TRUE, sort = FALSE)
                   for (v in VC) { o <- paste0("old_", v); i <- which(hc[[v]] == "" & !is.na(hc[[o]])); set(hc, i, v, hc[[o]][i]); hc[, (o) := NULL] } }
}
fwrite(hc, HCF)
cat("Hand-check list:", nrow(hc), "cells\n"); print(hc[, .N, by = check])


# ---------------- paper: summary table and number macros ----------------
A <- R[round != "P" & year != 2024 & next_round != ""]
A[, grp := fcase(disc %in% c("100m","200","100H","110H"), "100--200m and short hurdles", disc %in% c("400","400H"), "400m and 400m hurdles",
                 disc %in% c("800","1500"), "800m and 1500m", default = "3000m--10,000m and steeplechase")]
A[, per := fcase(year <= 1999, "1983--1999", year <= 2011, "2000--2011", default = "2012--2025")]
A[, status := fcase(doc_source == "none (WA inference only)" | !(doc_consistent %in% TRUE), "prov", q_doc > 0, "q", default = "place")]
cellfmt <- function(d) if (!nrow(d)) "--" else sprintf("%d/%d", sum(d$status == "q"), sum(d$status != "prov"))
rows <- list()
for (rt in c("Round before the final", "Earlier rounds")) for (g in c("100--200m and short hurdles", "400m and 400m hurdles", "800m and 1500m", "3000m--10,000m and steeplechase")) {
  d <- A[grp == g & (next_round == "F") == (rt == "Round before the final")]
  rows[[length(rows) + 1]] <- c(rt, g, unlist(lapply(c("WC","OG"), function(ty) sapply(c("1983--1999","2000--2011","2012--2025"), function(p) cellfmt(d[type == ty & per == p])))))
}
tb <- do.call(rbind, rows)
lines <- c("\\begin{table}[htbp]\\centering\\footnotesize",
  "\\caption{Rounds with time-qualifying places, by event group and period}\\label{tab:rules}",
  "\\begin{threeparttable}", "\\begin{tabular}{L{2.2cm}L{3.5cm}*{6}{c}}", "\\toprule",
  " & & \\multicolumn{3}{c}{World Championships} & \\multicolumn{3}{c}{Olympic Games} \\\\ \\cmidrule(lr){3-5}\\cmidrule(lr){6-8}",
  "Round & Events & 1983--99 & 2000--11 & 2012--25 & 1984--96 & 2000--08 & 2012--21 \\\\ \\midrule")
for (i in seq_len(nrow(tb))) lines <- c(lines, paste0(if (i == 1 || tb[i, 1] != tb[i - 1, 1]) tb[i, 1] else "", " & ", paste(tb[i, -1], collapse = " & "), " \\\\"))
lines <- c(lines, "\\bottomrule", "\\end{tabular}", "\\begin{tablenotes}\\footnotesize",
  sprintf(paste0("\\item \\textit{Notes:} Each entry is the number of competition $\\times$ event $\\times$ round cells whose documented ",
    "advancement rule includes time-qualifying places (``fastest losers''), over the number of cells with a documented rule. ",
    "Olympic Games are 1984--2021 (Paris 2024 excluded). Rules are taken from the World Athletics Championships Statistics Handbook ",
    "(World Championships 1983--2017), Olympedia round formats and qualification marks (Olympic Games), and Wikipedia event pages, ",
    "and are accepted only if they reproduce the number of athletes observed in the next round (allowing for up to %d additional ",
    "advancers on appeal and %d fewer through withdrawals). The rules for the %d cells with no consistent documentary rule were ",
    "verified by hand. %s The full table is \\texttt{data/clean/round\\_rules\\_documented.csv} ",
    "in the replication materials."), TOL_HI, -TOL_LO, A[doc_source == "Hand verification", .N],
    if (A[status == "prov", .N] > 0) sprintf("A further %d cells with no rule are excluded.", A[status == "prov", .N]) else ""),
  "\\end{tablenotes}", "\\end{threeparttable}", "\\end{table}")
writeLines(lines, "paper/tables/tab_round_rules.tex")
mac <- function(n, v) sprintf("\\newcommand{\\%s}{%s}", n, v)
f <- function(x) format(x, big.mark = ",")
writeLines(c(mac("NRuleCells", f(nrow(A))), mac("NRuleDoc", f(A[status != "prov", .N])),
             mac("NRuleTimeq", f(A[status == "q", .N])), mac("NRulePlaceOnly", f(A[status == "place", .N])),
             mac("NRulePlaceOnlyPF", f(A[status == "place" & next_round == "F", .N])), mac("NRuleProv", f(A[status == "prov", .N])),
             mac("NRuleHB", f(A[doc_source == "WA Statistics Handbook" & status != "prov", .N])),
             mac("NRuleOL", f(A[grepl("Olympedia", doc_source) & status != "prov", .N])),
             mac("NRuleWP", f(A[grepl("Wikipedia", doc_source) & status != "prov", .N])),
             mac("NRuleHV", f(A[doc_source == "Hand verification", .N])),
             mac("NRuleExact", f(A[status != "prov" & adv_gap == 0, .N])),
             mac("NRuleInfWrong", f(A[status != "prov" & (q_inf > 0) != (q_doc > 0), .N])),
             mac("RuleTolHi", TOL_HI), mac("RuleTolLo", -TOL_LO)),
           "paper/numbers_rules.tex")
