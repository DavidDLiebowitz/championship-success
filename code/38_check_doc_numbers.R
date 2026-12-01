# Consistency check: every count stated in the replication documentation (docs/DATA_PROVENANCE.md,
# data/verification/ADVANCEMENT_RULES.md, README.md) is recomputed from the data or read from the paper's number macros
# (paper/numbers.tex, paper/numbers_rules.tex), so that the documentation and the paper cannot drift apart.
# Run after 10_make_tables.R and after compiling the paper (it also checks table numbers in paper/main.aux).
# Writes output/tables/doc_number_check.csv and stops with an error if any check fails.
# A check whose phrase is not found also fails: rewording a documented count requires updating its check here.
suppressMessages(library(data.table))
rdtxt <- function(f) { x <- paste(readLines(f, encoding = "UTF-8", warn = FALSE), collapse = " "); x <- gsub("\\*\\*", "", x); gsub("\\s+", " ", x) }
DOC <- list(DP = rdtxt("../docs/DATA_PROVENANCE.md"), AR = rdtxt("../data/verification/ADVANCEMENT_RULES.md"), RM = rdtxt("../README.md"))
WORDS <- c(no = 0, none = 0, one = 1, two = 2, three = 3, four = 4, five = 5, six = 6, seven = 7, eight = 8, nine = 9, ten = 10)
num <- function(s) { s <- tolower(gsub("−", "-", gsub(",", "", s))); ifelse(s %in% names(WORDS), WORDS[s], suppressWarnings(as.numeric(s))) }
rdmac <- function(f) { l <- readLines(f, warn = FALSE); m <- regmatches(l, regexec("\\\\newcommand\\{\\\\([A-Za-z]+)\\}\\{(.*)\\}$", l))
  m <- m[lengths(m) == 3]; setNames(sapply(m, `[`, 3), sapply(m, `[`, 2)) }
MAC <- c(rdmac("../paper/numbers.tex"), rdmac("../paper/numbers_rules.tex"))
mc <- function(n) { if (!n %in% names(MAC)) stop("macro not found: ", n); num(MAC[[n]]) }
res <- list()
chk <- function(doc, what, pattern, expected) {
  m <- regmatches(DOC[[doc]], regexec(pattern, DOC[[doc]], perl = TRUE))[[1]]
  if (!length(m)) { res[[length(res) + 1]] <<- data.table(doc = doc, what = what, stated = "", expected = paste(expected, collapse = "; "), status = "PHRASE NOT FOUND"); return(invisible()) }
  st <- num(m[-1]); ok <- length(st) == length(expected) && all(abs(st - expected) < 1e-9)
  res[[length(res) + 1]] <<- data.table(doc = doc, what = what, stated = paste(m[-1], collapse = "; "), expected = paste(expected, collapse = "; "), status = if (ok) "ok" else "MISMATCH") }

## ---- Data ----------------------------------------------------------------------------------------------------------
cr <- fread("../data/clean/championship_results.csv", colClasses = list(character = "aa_id"))
rd_all <- fread("../data/clean/rd_analysis.csv", colClasses = list(character = "aa_id"))
rdn <- fread("../data/clean/rd_analysis_nonadv_none.csv", colClasses = list(character = "aa_id"))
ath <- fread("../data/clean/athletes.csv", colClasses = list(character = "aa_id"))
ol <- fread("../data/clean/olympedia_wa_links.csv", colClasses = list(character = "wa_aa_id"))
A <- fread("../data/clean/round_rules_documented.csv")[year != 2024 & next_round != ""]
P <- A[round == "P"]; A <- A[round != "P"]   # preliminary rounds of the sprints: not in the paper's counts (as in 14)
hc <- fread("../data/verification/hand_check_round_rules.csv")
tb <- fread("../data/verification/hand_tiebreaks.csv")
la <- fread("../data/verification/la84_crosscheck_summary.csv")
exh <- fread("../output/tables/exhibition_finalists_excluded.csv")
dq <- fread("../data/verification/retroactive_dq_advancers.csv", colClasses = list(character = "wa_id"))[comp_year != 2024]
dn <- fread("../data/verification/retroactive_dq_nonadvancers.csv")[comp_year != 2024]
cf <- fread("../data/verification/nonadv_restore_conflicts.csv")
hm <- fread("../data/verification/hand_recovered_marks.csv")
ha <- fread("../data/verification/hand_advancement_codes.csv", colClasses = list(character = "wa_id"))
hca <- fread("../data/verification/hand_check_advancement.csv")
hsl <- fread("../data/verification/hand_search_list.csv")
bl <- fread("../data/verification/blind_recode_agreement.csv")
yes <- function(x) x %in% c(TRUE, "TRUE", "yes", "Yes")
# primary sample, as in 09: first heat of the round before the final, documented rule, first appearance per athlete
fo <- function(d) d[doc_ok == 1 & pre_final == 1 & first_heat == 1][order(comp_date, as.IDate(date, format = "%d-%m-%Y"), round_ord, discipline)][, .SD[1], by = aa_id]
p_in <- fo(rd_all); p_old <- fo(rdn)
mv <- merge(p_in[, .(aa_id, cell, x_pct)], p_old[, .(aa_id, cell, xo = x_pct)], by = c("aa_id", "cell"))[abs(x_pct - xo) > 1e-9]
p_rounds <- rd_all[doc_ok == 1 & pre_final == 1 & first_heat == 1]
lk <- dn[verified_reason != "" & !is.na(verified_reason) & grepl("Looked up by Claude", verifier_notes)]   # look-ups, not the author's checks
unrec_adv <- dq[recovered != TRUE & !wa_id %in% ha[code %in% c("qJ", "qR"), wa_id]]

## ---- DATA_PROVENANCE.md -------------------------------------------------------------------------------------------
chk("DP", "results, championships, results without Paris 2024", "The data combine ([0-9,]+) athlete-round results from ([0-9]+) championships \\(([0-9,]+) without Paris 2024",
    c(nrow(cr), uniqueN(cr[, paste(comp_year, comp_type)]), mc("NResults")))
chk("DP", "career histories", "with ([0-9,]+) athlete career histories", nrow(ath))
chk("DP", "championships by type", "([0-9]+) championships: ([0-9]+) World Championships \\(1983–2025\\) and ([0-9]+) Olympic Games",
    c(uniqueN(cr[, paste(comp_year, comp_type)]), uniqueN(cr[comp_type == "WC", comp_year]), uniqueN(cr[comp_type == "OG", comp_year])))
chk("DP", "LA84 cross-check", "Near the cutoff, ([0-9]+) of these rounds were cross-checked against the official reports \\(LA84 page text\\): ([0-9]+) confirmed, ([0-9]+) inconclusive [^;]*?, ([0-9]+) not found",
    c(nrow(la), la[result == "confirmed", .N], la[result == "inconclusive", .N], la[result == "not found", .N]))
chk("DP", "masters exhibition athletes", "Their ([0-9]+) athletes are dropped", nrow(exh))
chk("DP", "athletes and profile requests", "The ([0-9,]+) athletes in the results include ([0-9]+) unlinked 1984–92 Olympians who have no WA page, hence ([0-9,]+) profile requests",
    c(uniqueN(cr$aa_id), mc("NOlyUnlinked"), uniqueN(cr$aa_id) - mc("NOlyUnlinked")))
chk("DP", "Olympians linked", "The ([0-9,]+) Olympians from 1984–1992 are linked [^;]*; ([0-9,]+) are linked, ([0-9]+) of them by hand",
    c(mc("NOlyAll"), mc("NOlyAll") - mc("NOlyUnlinked"), mc("NOlyHand")))
chk("DP", "rule cells", "For each of the ([0-9,]+) competition × event × round cells", mc("NRuleCells"))
chk("DP", "exact rules and hand rules", "([0-9,]+) rules reproduce the number of advancers exactly\\. ([0-9]+) were set or checked by hand", c(mc("NRuleExact"), mc("NRuleHV")))
chk("DP", "handbook links", "Of the ([0-9]+) handbook-linked cells, ([0-9]+) are strong links, .*? and ([0-9]+) are weak",
    c(A[!is.na(hb_link) & hb_link != "", .N], A[grepl("^strong", hb_link), .N], A[grepl("^weak", hb_link), .N]))
w <- A[grepl("^weak", hb_link)]
chk("DP", "weak links with a Wikipedia rule", "Of the ([0-9]+) weak links that also have a Wikipedia rule, ([0-9]+) agree",
    c(w[!is.na(wt_k), .N], w[!is.na(wt_k) & wt_k == hb_k & wt_q == hb_q, .N]))
chk("DP", "Olympedia formats", "Of the ([0-9]+) cells with an Olympedia format", A[!is.na(ol_k), .N])
chk("DP", "cells with time-qualifying places", "Only the ([0-9,]+) cells with time-qualifying places", mc("NRuleTimeq"))
chk("DP", "outcome-ordered ties", "who advanced \\((\\w+) cases, none in the primary sample", uniqueN(tb[grepl("assumed", basis, ignore.case = TRUE), case]))
chk("DP", "hand tiebreaks", "The ([0-9]+) hand tiebreaks", nrow(tb))
chk("DP", "annulled advancers", "([0-9]+) advancers had results annulled later, [^.]*\\. Their result is kept as it stood on the day, with original marks recovered for ([0-9]+)", c(mc("NDQAdv"), mc("NDQRec")))
chk("DP", "annulled non-advancers", "Of ([0-9]+) non-advancers listed as DQ", mc("NDQNonAdv"))
chk("DP", "non-advancer doping annulments", "([0-9]+) are classified as anti-doping annulments", mc("NDQNonAdvDoping"))
chk("DP", "non-advancer times restored", "Original times are restored for ([0-9]+)", mc("NDQNonAdvRest"))
chk("DP", "restorations still in conflict", "and (\\w+) conflicts remain", nrow(cf))
chk("DP", "qualifiers moved by restoration", "moves the running variable of ([0-9]+) time qualifiers in ([0-9]+) rounds", c(nrow(mv), uniqueN(mv$cell)))
chk("DP", "annulled athletes not observations", "There are ([0-9]+) in the primary sample: ([0-9]+) finalists and ([0-9]+) non-advancers",
    c(p_in[annul_window == 1, .N], p_in[annul_window == 1 & D == 1, .N], p_in[annul_window == 1 & D == 0, .N]))
chk("DP", "broadest sample", "0 mismatches among ([0-9,]+) athlete-rounds in the broadest sample", nrow(rd_all))
chk("DP", "hand-search list", "lists the ([0-9]+) lower-priority entries", nrow(hsl))
chk("DP", "blind coding cases", "a blind second coding of ([0-9]+) cases", nrow(bl))
chk("DP", "blind coding sample", "resolved a seeded random ([0-9]+) of the hand resolutions plus the remaining assumption case", nrow(bl) - 1)
chk("DP", "blind coding agreement", "agreed on the flagged athlete's status in ([0-9]+) of ([0-9]+) cases and on the round's rule in ([0-9]+) of ([0-9]+) \\(([0-9]+) at high confidence\\)",
    c(sum(yes(bl$status_agree)), nrow(bl), sum(yes(bl$rule_agree)), nrow(bl), bl[confidence == "high", .N]))
chk("DP", "balance (analytic sample)", "Pre-race points differ by \\+([0-9.]+) points \\(p = ([0-9.]+)\\), and a joint test of all (\\w+) characteristics does not reject balance \\(p = ([0-9.]+)\\)",
    c(mc("BalScoreEst"), mc("BalScoreP"), mc("JointBalDF"), mc("JointBalP")))

## ---- ADVANCEMENT_RULES.md -----------------------------------------------------------------------------------------
chk("AR", "preliminary rounds left out", "preliminary rounds held in the sprints from 2011 \\(([0-9]+) cells\\)", nrow(P))
chk("AR", "rule cells", "([0-9,]+) cells, all with a rule", mc("NRuleCells"))
chk("AR", "rule sources", "Sources: ([0-9]+) from the handbook, ([0-9]+) from Olympedia \\(([0-9]+) format statements, ([0-9]+) from Q/q marks\\), ([0-9]+) from Wikipedia \\(([0-9]+) rule statements, ([0-9]+) from Q/q marks\\), and ([0-9]+) verified by hand",
    c(A[doc_source == "WA Statistics Handbook", .N], A[grepl("^Olympedia", doc_source), .N], A[doc_source == "Olympedia format", .N], A[doc_source == "Olympedia Q/q marks", .N],
      A[grepl("^Wikipedia", doc_source), .N], A[doc_source == "Wikipedia rule text", .N], A[doc_source == "Wikipedia Q/q marks", .N], A[doc_source == "Hand verification", .N]))
chk("AR", "exact rules", "Exact match: ([0-9,]+) rules", mc("NRuleExact"))
chk("AR", "time-qualifier cells", "With time-qualifier places: ([0-9,]+)", mc("NRuleTimeq"))
chk("AR", "place-only cells", "Place-only: ([0-9]+), of which ([0-9]+) immediately precede a final", c(mc("NRulePlaceOnly"), mc("NRulePlaceOnlyPF")))
chk("AR", "old inference wrong", "had any time qualifiers in ([0-9]+) cells", mc("NRuleInfWrong"))
chk("AR", "hand-check rule list", "hand_check_round_rules\\.csv` \\(([0-9]+) cells\\)", nrow(hc))
chk("AR", "hand-check rule list: categories", "the ([0-9]+) hand-verified cells .*?overruled \\(([0-9]+)\\); .*?implies \\(([0-9]+)\\)",
    c(hc[check == "hand verified", .N], hc[check == "a source was overruled", .N], hc[check == "fewer advancers than the rule implies", .N]))
chk("AR", "annulled advancers", "There are ([0-9]+) such athlete-rounds outside Paris 2024", mc("NDQAdv"))
chk("AR", "recovered marks", "Recovered: ([0-9]+) of ([0-9]+), [^.]*?including ([0-9]+) recovered automatically", c(mc("NDQRec"), mc("NDQAdv"), hm[grepl("^auto", source), .N]))
chk("AR", "annulment reasons", "Reason: ([0-9]+) cases a source or the verifier gives as anti-doping; ([0-9]+) inferred [^;]*; ([0-9]+) unclassified",
    c(dq[dq_type == "retroactive (anti-doping)", .N], dq[grepl("inferred", dq_type), .N], dq[dq_type == "unclassified", .N]))
chk("AR", "unrecovered advancers", "Not recovered \\(([0-9]+) athlete-rounds", nrow(unrec_adv))
chk("AR", "annulled non-advancers", "There are ([0-9]+) such athlete-rounds \\(excluding Paris 2024; rounds with a next round\\)", mc("NDQNonAdv"))
chk("AR", "non-advancer doping annulments", "Anti-doping annulments \\(([0-9]+), stated or inferred\\)", mc("NDQNonAdvDoping"))
chk("AR", "non-advancer times restored", "Original times are restored for ([0-9]+)", mc("NDQNonAdvRest"))
chk("AR", "restorations still in conflict", "(\\w+) conflicts remain, and the list is empty", nrow(cf))
chk("AR", "non-advancer look-ups", "Look-ups: ([0-9]+) cases [^:]*: ([0-9]+) in-race infractions, ([0-9]+) with no time \\(DNS, DNF\\), ([0-9]+) slower [^)]*\\), and ([0-9]+) with no source time",
    c(nrow(lk), lk[grepl("^in-race", verified_reason), .N], lk[grepl("^no time", verified_reason), .N], lk[grepl("^slower", verified_reason), .N], lk[grepl("^no source", verified_reason), .N]))
chk("AR", "qualifiers moved by restoration", "in the primary sample, ([0-9]+) time qualifiers in ([0-9]+) rounds move", c(nrow(mv), uniqueN(mv$cell)))
chk("AR", "primary sample", "([0-9,]+) athletes \\(([0-9,]+) athlete-rounds\\), of whom ([0-9,]+) competed", c(mc("NMain"), mc("NMainRounds"), mc("NMainH")))
chk("AR", "annulled athletes excluded", "([0-9]+) athletes whose own results were annulled \\(([0-9]+) finalists and ([0-9]+) non-advancers\\)",
    c(p_in[annul_window == 1, .N], p_in[annul_window == 1 & D == 1, .N], p_in[annul_window == 1 & D == 0, .N]))
chk("AR", "primary sample with annulled athletes", "with them, ([0-9,]+) and ([0-9,]+)", c(nrow(p_in), p_in[followup_ok == 1, .N]))
chk("AR", "secondary sample", "secondary sample: ([0-9,]+) athletes", mc("NSec"))
chk("AR", "mismatch counts", "0 mismatches among ([0-9,]+) primary athlete-rounds \\(including annulled athletes\\) and among ([0-9,]+) athlete-rounds", c(nrow(p_rounds), nrow(rd_all)))
chk("AR", "hand-check advancement file", "the file now holds ([0-9]+) rows that document resolved cases and exclusions \\(([0-9]+) B2 ties resolved, ([0-9]+) C, ([0-9]+) marked qR/qJ, ([0-9]+) presumed referee/jury advancements, ([0-9]+) solo reruns\\)",
    c(nrow(hca), hca[grepl("^B2", category), .N], hca[grepl("^C", category), .N], hca[grepl("marked qR/qJ", category), .N], hca[grepl("presumed", category), .N], hca[grepl("solo rerun", category), .N]))
chk("AR", "hand-verified rules", "([0-9]+) round rules: ([0-9]+) from the verifier, ([0-9]+) from Wikipedia Q/q marks",
    c(hc[check == "hand verified", .N], hc[check == "hand verified" & !grepl("^auto", verified_source), .N], hc[check == "hand verified" & grepl("^auto", verified_source), .N]))
chk("AR", "hand-recovered marks", "([0-9]+) original times and places of later-disqualified athletes: ([0-9]+) entered by hand \\(([0-9]+) from the verifier, ([0-9]+) from Wikipedia checked by hand\\) and ([0-9]+) recovered automatically",
    c(nrow(hm), hm[!grepl("^auto", source), .N], hm[grepl("verifier", source), .N], hm[!grepl("^auto|verifier", source), .N], hm[grepl("^auto", source), .N]))
chk("AR", "hand advancement codes", "([0-9]+) athlete codes: `qR`/`qJ` [^(]*\\(([0-9]+)\\); `Q` [^(]*\\(([0-9]+);",
    c(nrow(ha), ha[code %in% c("qR", "qJ"), .N], ha[code == "Q", .N]))
chk("AR", "open cases", "Open: ([0-9]+) later-disqualified advancers [^)]*\\), and the ([0-9]+) non-advancers with no source time", c(nrow(unrec_adv), lk[grepl("^no source", verified_reason), .N]))

## ---- README ------------------------------------------------------------------------------------------------------
chk("RM", "primary persistence estimate", "seasons internationally active: ([\u22120-9.]+) \\(robust 95 percent CI ([\u22120-9.]+) to ([\u22120-9.]+)\\)", c(mc("PersisthEst"), mc("PersisthLo"), mc("PersisthHi")))
chk("RM", "primary percent-change estimate", "percent change in best time: ([\u22120-9.]+) \\(([\u22120-9.]+) to ([\u22120-9.]+)\\)", c(mc("PctchangehEst"), mc("PctchangehLo"), mc("PctchangehHi")))

## ---- Cross-file checks ---------------------------------------------------------------------------------------------
add_x <- function(what, ok, stated, expected) res[[length(res) + 1]] <<- data.table(doc = "paper/README", what = what, stated = stated, expected = expected, status = if (ok) "ok" else "MISMATCH")
# Appendix table numbers cited in the documentation
aux <- if (file.exists("../paper/main.aux")) readLines("../paper/main.aux", warn = FALSE) else character()
lab <- function(l) { x <- regmatches(aux, regexec(sprintf("\\\\newlabel\\{%s\\}\\{\\{([^}]*)\\}", l), aux)); x <- x[lengths(x) == 2]; if (length(x)) x[[1]][2] else NA }
dc_lab <- lab("tab:datacheck")
for (d in c("DP", "AR")) { refs <- unique(regmatches(DOC[[d]], gregexpr("Appendix Table B[0-9]+", DOC[[d]]))[[1]])
  for (r in refs) add_x(paste0(d, ": '", r, "' is the data-construction checks table"), sub("Appendix Table ", "", r) == dc_lab, r, paste("tab:datacheck =", dc_lab)) }
# Title of the paper in the documentation
mt <- paste(readLines("../paper/main.tex", warn = FALSE), collapse = " ")
ttl <- gsub("\\s+", " ", gsub("\\\\\\\\", "", regmatches(mt, regexec("\\\\title\\{(.*?)\\\\thanks", mt))[[1]][2]))
ttl <- trimws(gsub(":\\s+", ": ", ttl))
add_x("DATA_PROVENANCE gives the paper's title", grepl(ttl, DOC$DP, fixed = TRUE), "", ttl)
# Build variants listed in the README
v08 <- regmatches(paste(readLines("08_build_analysis.R", warn = FALSE), collapse = " "), regexec("VARIANT %in% c\\(([^)]*)\\)", paste(readLines("08_build_analysis.R", warn = FALSE), collapse = " ")))[[1]][2]
v08 <- setdiff(gsub("[\" ]", "", strsplit(v08, ",")[[1]]), "main")
miss <- v08[!sapply(v08, function(v) grepl(paste0("`", v, "`"), DOC$RM, fixed = TRUE))]
add_x("README lists every build variant of 08", !length(miss), paste(setdiff(v08, miss), collapse = ", "), paste(v08, collapse = ", "))

# Every file the documentation names exists in the repository (raw cache and placeholders excluded): a path is checked
# as given (relative to the project root, or to code/ for a bare script name); a bare file name must exist somewhere.
gi <- readLines("../.gitignore", warn = FALSE); gi <- sub("/$", "", gi[!grepl("^#|^\\s*$", gi)])
ignored <- function(p) any(startsWith(p, gi[!grepl("\\*", gi)])) || any(sapply(gi[grepl("\\*", gi)], function(g) grepl(glob2rx(g), p)))
repo <- setdiff(list.files("..", recursive = TRUE), list.files("../data/raw", recursive = TRUE, full.names = FALSE))
repo <- repo[!sapply(repo, ignored)]
for (d in c("DP", "AR", "RM")) {
  toks <- unique(regmatches(DOC[[d]], gregexpr("`[^`]+`", DOC[[d]]))[[1]]); toks <- gsub("`", "", toks)
  toks <- toks[grepl("\\.(csv|R|js|md|json|tex|txt|pdf)$", toks) & !grepl("<|\\*|^data/raw/|^\\.\\./|^https?:| ", toks)]
  for (t in toks) { ok <- if (grepl("/", t)) t %in% repo || paste0("code/", t) %in% repo else any(basename(repo) == t)
    add_x(paste0(d, ": file named in the documentation exists: ", t), ok, t, if (ok) t else "not in the repository") } }
# Every script in code/ is listed in the README's script table, and every script the table lists exists
rd_tab <- regmatches(DOC$RM, gregexpr("`(code/)?([0-9]{2}[a-z]?|fix|update)_[A-Za-z0-9_]+\\.(R|js)`", DOC$RM))[[1]]
rd_tab <- unique(sub("^code/", "", gsub("`", "", rd_tab))); scripts <- basename(repo[startsWith(repo, "code/") & grepl("\\.(R|js)$", repo)])
add_x("README lists every script in code/", all(scripts %in% rd_tab), paste(setdiff(scripts, rd_tab), collapse = ", "), "all listed")
add_x("Every script the README lists exists in code/", all(rd_tab %in% scripts), paste(setdiff(rd_tab, scripts), collapse = ", "), "all exist")

res <- rbindlist(res)
dir.create("../output/tables", showWarnings = FALSE, recursive = TRUE)
fwrite(res, "../output/tables/doc_number_check.csv")
cat(sprintf("%d checks: %d ok, %d failed\n", nrow(res), res[status == "ok", .N], res[status != "ok", .N]))
if (res[status != "ok", .N]) { print(res[status != "ok"], nrows = 200); stop("documentation and build disagree; see output/tables/doc_number_check.csv") }
