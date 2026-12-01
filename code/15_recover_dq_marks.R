# Disqualified athletes: recover original marks and classify the disqualification.
#
# Treatment is defined by what happened on the day: an athlete who appears in the next round advanced (treated),
# whatever happened later. World Athletics now lists retroactively annulled results as "DQ" with no time, so for
# athletes who advanced and are now listed as DQ we recover the original time and place and classify why:
#   * "retroactive (anti-doping)": results annulled later (doping, biological passport, whereabouts). The athlete
#     ran, advanced, and raced the next round -> kept in the sample, treated if non-automatic, and the original
#     time counts toward everyone else's cutoff.
#   * "in-race infraction, advanced on protest/appeal": disqualified for a technical infraction in this round but
#     still started the next round (advanced under protest or on appeal) -> an appeal-type advancement, excluded
#     from the sample and from the cutoff, like qR/qJ advancers.
#   * "unclassified": no source states the reason -> classified by whether the athlete's later rounds at the same
#     championship are also annulled (as with anti-doping annulments) and listed for hand verification.
# Athletes disqualified who did NOT advance: an in-race infraction (false start, lane, obstruction) leaves no valid
# time, so they are excluded from the sample and the cutoff, as in the official results. But a later anti-doping
# annulment also removes non-advancers' times, and on the day those times counted toward the cutoffs of the time
# qualifiers. Their original marks are recovered from the same sources and, where the annulment is for doping, restored
# in the cutoffs (08_build_analysis.R); they are never observations, like other annulled athletes.
# Sources for the original mark, in order: WA Statistics Handbook (Doha 2019; "Johnson DQ (r10.8) (10.24)"),
# Olympedia (bracketed time "[9:23.06]" with a footnote on the reason), Wikipedia results tables.
# Output: data/clean/dq_recovered_marks.csv, data/clean/dq_recovered_marks_nonadv.csv;
#         data/verification/retroactive_dq_advancers.csv, data/verification/retroactive_dq_nonadvancers.csv
suppressPackageStartupMessages(library(data.table))
setwd(file.path(dirname(normalizePath(sub("--file=", "", grep("--file=", commandArgs(FALSE), value = TRUE)))), ".."))
norm <- function(s) gsub("[^a-z ]", " ", tolower(iconv(s, from = "UTF-8", to = "ASCII//TRANSLIT", sub = "")))
fam  <- function(nm) { t <- strsplit(nm, " ")[[1]]; u <- t[t == toupper(t) & grepl("[A-Z]", t)]; if (!length(u)) u <- tail(t, 1); trimws(norm(paste(u, collapse = " "))) }
hasfam <- function(f, w) { ft <- strsplit(f, " +")[[1]]; ft <- ft[nchar(ft) > 1]; wt <- strsplit(trimws(w), " +")[[1]]; length(ft) > 0 && all(ft %in% wt) }
tosec <- function(t) vapply(strsplit(t, ":"), function(z) if (length(z) == 2) 60*as.numeric(z[1]) + as.numeric(z[2]) else as.numeric(z[1]), 0)
KEYS <- c("comp_year","comp_type","sex","discipline","round")

cr <- fread("data/clean/championship_results.csv", colClasses = list(character = c("aa_id","wa_id")), encoding = "UTF-8")
cr[, is_dq := is.na(sec) & grepl("DQ", mark_raw)]
# Other results of the same athlete at the same championship (any event or round): an anti-doping annulment removes
# all of them, an in-race infraction only the race itself.
oth <- cr[, .(aa_id, comp_year, comp_type, o_disc = discipline, o_round = round, o_dq = is_dq)]
recover_marks <- function(dq) {
  dq <- copy(dq)
  dq[, family := vapply(name, fam, "")]
  # later rounds at the same championship also annulled? (pattern of an anti-doping annulment)
  later <- merge(dq[, .(wa_id, comp_year, comp_type, discipline, round_ord)],
                 cr[, .(wa_id, comp_year, comp_type, discipline, lr = round_ord, ldq = is_dq)],
                 by = c("wa_id","comp_year","comp_type","discipline"))[lr > round_ord]
  later <- later[, .(later_rounds = .N, later_all_dq = all(ldq)), by = .(wa_id, comp_year, comp_type, discipline, round_ord)]
  dq <- merge(dq, later, by = c("wa_id","comp_year","comp_type","discipline","round_ord"), all.x = TRUE)
  
  cand <- list()
  # ---- (0) Hand verification: data/verification/hand_recovered_marks.csv (takes precedence) ----
  if (file.exists("data/verification/hand_recovered_marks.csv")) {
    hm <- fread("data/verification/hand_recovered_marks.csv", colClasses = list(character = c("wa_id","mark","orig_place")))
    hm[, discipline := as.character(discipline)]
    cand$hv <- hm[, .(wa_id, comp_year, comp_type, discipline, round, rec_sec = tosec(mark), rec_mark = mark,
                      rec_place = suppressWarnings(as.integer(orig_place)), reason = paste("hand verified:", reason),
                      doping = grepl("dop", reason, ignore.case = TRUE), infraction = grepl("lane|infraction|false start", reason, ignore.case = TRUE),
                      source = "Hand verification")]
  }
  # ---- (1) Handbook (World Championships 1983-2017) ----
  hb <- fread("data/clean/handbook_dq_marks_wc2019.csv", encoding = "UTF-8", colClasses = list(character = c("rule_code","mark","heat","orig_place")))
  rr <- fread("data/clean/round_rules_documented.csv")[!is.na(hb_page)]
  hbl <- merge(hb, rr[, .(page = hb_page, hb_rule, comp_year = year, comp_type = type, sex, discipline = as.character(disc), round)], by = c("page","hb_rule"))
  m <- merge(dq[, c("wa_id", KEYS, "heat", "family"), with = FALSE], hbl, by = KEYS, allow.cartesian = TRUE, suffixes = c("", ".hb"))
  m <- m[mapply(hasfam, family, norm(name))]
  # A handbook page can hold the same round of several championships under one heading, so a (page, heading) key can
  # link one printed mark to several cells; an athlete annulled at two of them got the other championship's mark
  # (Yevdokimova 2011 WC 1500 m SF1 took her 2009 4:04.93; Abeylegesse 2009 WC 5000 m heats took her 2007 15:06.26).
  # A mark is ambiguous if it matches an athlete listed as DQ (advanced or not) in more than one cell. An ambiguous mark
  # is kept only in a cell where the athlete ran in the printed heat and the mark fits that heat: its rank by time among
  # the heat's other finishers within one of the printed place, or, with no place printed, no more than 1 percent faster
  # than the heat's fastest other finisher. Otherwise it is left to the other sources.
  alldq <- cr[is_dq == TRUE, c("wa_id", KEYS, "name"), with = FALSE][, family := vapply(name, fam, "")][, name := NULL]
  amb <- merge(alldq, hbl, by = KEYS, allow.cartesian = TRUE)[mapply(hasfam, family, norm(name))]
  amb <- amb[, .(n_cells = uniqueN(paste(comp_year, comp_type, round))), by = .(page, hb_rule, name, mark)]
  m <- merge(m, amb, by = c("page", "hb_rule", "name", "mark"), all.x = TRUE)[is.na(n_cells), n_cells := 1L]
  if (any(m$n_cells > 1)) {
    fits <- function(i) { x <- m[i]; s <- tosec(x$mark); p <- suppressWarnings(as.integer(x$orig_place)); hh <- suppressWarnings(as.integer(x$heat.hb))
      if (!is.na(hh) && hh != x$heat) return(FALSE)
      o <- cr[comp_year == x$comp_year & comp_type == x$comp_type & sex == x$sex & discipline == x$discipline & round == x$round &
              heat == x$heat & wa_id != x$wa_id & !is.na(sec) & sec > 0, sec]
      if (!length(o) || is.na(s)) return(FALSE)
      if (!is.na(p)) abs(1 + sum(o < s - 1e-9) - p) <= 1 else s >= 0.99 * min(o) }
    m[, keep := n_cells == 1]
    for (i in which(m$n_cells > 1)) m$keep[i] <- fits(i)
    if (m[n_cells > 1 & keep == FALSE, .N]) { cat("handbook marks dropped as ambiguous (wrong championship):\n"); print(m[n_cells > 1 & keep == FALSE, .(comp_year, sex, discipline, round, heat, name, mark, orig_place)]) }
    if (m[n_cells > 1 & keep == TRUE, .N]) { cat("ambiguous handbook marks kept (fit the heat):\n"); print(m[n_cells > 1 & keep == TRUE, .(comp_year, sex, discipline, round, heat, name, mark, orig_place)]) }
    m <- m[keep == TRUE] }
  if (nrow(m)) cand$hb <- m[, .(wa_id, comp_year, comp_type, discipline, round, rec_sec = tosec(mark), rec_mark = mark,
                                rec_place = suppressWarnings(as.integer(orig_place)), reason = paste0("handbook rule ", rule_code),
                                doping = grepl("^r(10|11|32|40)\\b|^r(10|11)\\.", rule_code), infraction = grepl("^r1[4-9][0-9]", rule_code),
                                source = "WA Statistics Handbook")]
  # ---- (2) Olympedia (Olympic Games 1996-2021) ----
  ol <- fread("data/clean/olympedia_dq_marks.csv", encoding = "UTF-8", colClasses = list(character = c("mark","note","qual")))
  ol[, comp_type := "OG"]; setnames(ol, c("year","disc"), c("comp_year","discipline")); ol[, discipline := as.character(discipline)]
  m <- merge(dq[, c("wa_id", KEYS, "heat", "family"), with = FALSE], ol, by = KEYS, allow.cartesian = TRUE, suffixes = c("", ".ol"))
  m <- m[mapply(hasfam, family, norm(name))]
  if (nrow(m)) cand$ol <- m[, .(wa_id, comp_year, comp_type, discipline, round, rec_sec = tosec(mark), rec_mark = mark, rec_place = NA_integer_,
                                reason = fifelse(note == "", "Olympedia: bracketed (annulled) time", paste("Olympedia:", note)),
                                doping = grepl("dop|drug|banned|passport|whereabouts|retroactiv|positive|steroid|stanozolol|testosterone|epo|turinabol|annul", note, ignore.case = TRUE) | note == "",
                                infraction = grepl("lane|obstruct|false start|hurdle|jostl", note, ignore.case = TRUE),
                                source = "Olympedia")]
  # ---- (3) Wikipedia ----
  wp <- fread("data/clean/wikipedia_results.csv", encoding = "UTF-8")[!is.na(wsec)]
  wp[, wn := norm(wname)]
  m <- merge(dq[, c("wa_id", KEYS, "heat", "family"), with = FALSE],
             wp[, .(comp_year = year, comp_type = type, sex, discipline = as.character(discipline), round = wround, wheat, wrank, wn, wtime, wsec)],
             by = KEYS, allow.cartesian = TRUE)
  m <- m[mapply(hasfam, family, wn)][is.na(wheat) | wheat == heat]
  if (nrow(m)) cand$wp <- m[, .(wa_id, comp_year, comp_type, discipline, round, rec_sec = wsec, rec_mark = wtime, rec_place = wrank,
                                reason = "Wikipedia: original time retained", doping = NA, infraction = NA, source = "Wikipedia")]
  
  C <- rbindlist(cand, fill = TRUE)
  C[, src_ord := match(source, c("Hand verification", "WA Statistics Handbook", "Olympedia", "Wikipedia"))]
  setorder(C, src_ord)
  best <- C[, .(rec_sec = rec_sec[1], rec_mark = rec_mark[1], rec_place = rec_place[which(!is.na(rec_place))[1]],
                sources = paste(unique(source), collapse = "; "), reason = paste(unique(reason), collapse = "; "),
                doping_src = any(doping %in% TRUE), infraction_src = any(infraction %in% TRUE),
                marks_agree = uniqueN(round(rec_sec, 2)) == 1),
            by = .(wa_id, comp_year, comp_type, discipline, round)]
  out <- merge(dq[, .(wa_id, aa_id, name, comp_year, comp_type, sex, discipline, round, heat, mark_raw, later_rounds, later_all_dq)],
               best, by = c("wa_id","comp_year","comp_type","discipline","round"), all.x = TRUE)
  out[, dq_type := fcase(infraction_src %in% TRUE & !(doping_src %in% TRUE), "in-race infraction, advanced on protest/appeal",
                         doping_src %in% TRUE, "retroactive (anti-doping)",
                         later_all_dq %in% TRUE, "retroactive (inferred: later rounds also annulled)",
                         default = "unclassified")]
  out[, recovered := !is.na(rec_sec)]
  ot <- merge(dq[, .(aa_id, comp_year, comp_type, discipline, round)], oth, by = c("aa_id","comp_year","comp_type"),
              allow.cartesian = TRUE)[!(o_disc == discipline & o_round == round)]
  ot <- ot[, .(other_results = .N, other_all_dq = all(o_dq)), by = .(aa_id, comp_year, comp_type, discipline, round)]
  out <- merge(out, ot, by = c("aa_id","comp_year","comp_type","discipline","round"), all.x = TRUE)
  out[is.na(other_results), `:=`(other_results = 0L, other_all_dq = FALSE)]
  out
}
# keep anything already entered by the verifier when a list is rebuilt
DV <- c("verified_mark","verified_reason","verifier_notes")
keep_verified <- function(out, path) {
  out[, `:=`(verified_mark = "", verified_reason = "", verifier_notes = "")]
  if (!file.exists(path)) return(out)
  old <- fread(path, colClasses = "character")
  for (v in DV) if (!v %in% names(old)) old[, (v) := ""]
  old <- old[, c("wa_id","comp_year","comp_type","discipline","round", DV), with = FALSE]
  old <- old[Reduce(`|`, lapply(DV, function(v) !is.na(get(v)) & get(v) != ""))]
  if (nrow(old)) {
    old[, comp_year := as.integer(comp_year)]; setnames(old, DV, paste0("old_", DV))
    out <- merge(out, old, by = c("wa_id","comp_year","comp_type","discipline","round"), all.x = TRUE, sort = FALSE)
    for (v in DV) { o <- paste0("old_", v); i <- which(out[[v]] == "" & !is.na(out[[o]])); set(out, i, v, out[[o]][i]); out[, (o) := NULL] }
  }
  out
}

## ---- Advanced, now listed as DQ ----
out <- recover_marks(cr[advanced == 1 & is_dq == TRUE])
cat("Advanced but now listed as DQ:", nrow(out), " | DQ and did not advance:", cr[advanced == 0 & is_dq == TRUE, .N], "\n")
fwrite(out[recovered == TRUE, .(wa_id, comp_year, comp_type, discipline, round, rec_sec, rec_mark, rec_place, dq_type, sources)],
       "data/clean/dq_recovered_marks.csv")
out <- keep_verified(out, "data/verification/retroactive_dq_advancers.csv")
setorder(out, recovered, comp_year, comp_type, sex, discipline, round, heat)
fwrite(out, "data/verification/retroactive_dq_advancers.csv")
cat("Recovered original marks:", out[recovered == TRUE, .N], "of", nrow(out), "\n")
print(out[, .N, by = .(dq_type, recovered)][order(dq_type)])
print(out[recovered == TRUE, .N, by = sources])
cat("Sources disagree on the mark:", out[marks_agree == FALSE, .N], "\n")
print(out[recovered == FALSE, .N, by = .(comp_year, comp_type)][order(comp_year)])

## ---- Did not advance, now listed as DQ (rounds before a later round only) ----
# Classified as for advancers, except that an annulment is inferred when every other result of the athlete at the
# championship is also annulled (non-advancers have no later rounds). Only anti-doping annulments get their marks
# restored in 08; in-race infractions and unclassified cases keep no time.
outn <- recover_marks(cr[advanced == 0 & is_dq == TRUE & round != "F"])
outn[, dq_type := fcase(grepl("hand verified", reason) & grepl("dop|annul", reason, ignore.case = TRUE), "retroactive (anti-doping)",
                        grepl("hand verified", reason) & grepl("lane|infraction|false start|obstruct", reason, ignore.case = TRUE), "in-race infraction",
                        infraction_src %in% TRUE & !(doping_src %in% TRUE), "in-race infraction",
                        doping_src %in% TRUE, "retroactive (anti-doping)",
                        other_results > 0 & other_all_dq %in% TRUE, "retroactive (inferred: other results at the championship also annulled)",
                        default = "unclassified")]
fwrite(outn[recovered == TRUE, .(aa_id, wa_id, comp_year, comp_type, discipline, round, rec_sec, rec_mark, rec_place, dq_type, sources)],
       "data/clean/dq_recovered_marks_nonadv.csv")
outn <- keep_verified(outn, "data/verification/retroactive_dq_nonadvancers.csv")
setorder(outn, comp_year, comp_type, sex, discipline, round, heat)
fwrite(outn, "data/verification/retroactive_dq_nonadvancers.csv")
cat("Non-advancers listed as DQ:", nrow(outn), "; original mark recovered:", outn[recovered == TRUE, .N], "\n")
print(outn[, .N, by = .(dq_type, recovered)][order(dq_type)])
