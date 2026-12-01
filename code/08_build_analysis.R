# Build the regression-discontinuity analysis file
#   unit: athlete x championship x discipline x round (non-automatic finishers in rounds with time-qualifier slots)
#   running variable: leave-one-out distance to the time-qualifying cutoff
suppressPackageStartupMessages({library(data.table); library(stringr)})
H <- 4L               # outcome horizon: seasons t+1, ..., t+H
LAST_SEASON <- 2026L  # last complete season observed (profiles scraped Nov 2026, after the outdoor season)
# Data-construction variants for the sensitivity checks (run as `Rscript 08_build_analysis.R <variant>`; the main build
# has no argument). Each variant writes data/clean/rd_analysis_<variant>.csv and leaves the main file untouched.
#   ht_none     hand-timed marks used as recorded (no conversion)
#   ht_drop     hand-timed marks dropped
#   indoor_wa   indoor marks in the study events take WA's own (short-track) points instead of the outdoor tables
#   appeal_timeq  presumed appeal advancers (no documentary marker) treated as time qualifiers
#   nonadv_none   original times of non-advancers later annulled for doping not restored (left out of the cutoffs)
VARIANT <- commandArgs(trailingOnly = TRUE)[1]; if (is.na(VARIANT)) VARIANT <- "main"
stopifnot(VARIANT %in% c("main", "ht_none", "ht_drop", "indoor_wa", "appeal_timeq", "nonadv_none"))
cat("variant:", VARIANT, "\n")
MAIN <- VARIANT == "main"   # only the main build writes the audit and verification outputs

cr <- fread("../data/clean/championship_results.csv", colClasses = list(character = c("aa_id", "wa_id")))
cr[, comp_date := as.IDate(comp_start, format = "%d-%m-%Y")]
# Exhibition races published under the event (found): World Athletics lists masters exhibition races at the
# 2015 World Championships (women's 400 m, men's 800 m) as a second "Final" of the event, and the parser merged them into
# the final. A finalist who did not run the event's preceding round cannot have qualified, so such rows are dropped
# (finals without a preceding round are untouched) and logged.
ev_cols <- c("comp_year", "comp_type", "sex", "discipline")
rnds <- unique(cr[, c(ev_cols, "round", "round_ord"), with = FALSE])
f_ord <- rnds[round == "F", c(ev_cols, "round_ord"), with = FALSE]; setnames(f_ord, "round_ord", "f_ord")
prev_r <- merge(rnds[round != "F"], f_ord, by = ev_cols)[round_ord < f_ord][order(-round_ord)][, .SD[1], by = ev_cols][, c(ev_cols, "round"), with = FALSE]
setnames(prev_r, "round", "prev_round")
fin <- merge(cr[round == "F", c(ev_cols, "aa_id", "name"), with = FALSE], prev_r, by = ev_cols)
prev_ath <- unique(cr[, c(ev_cols, "round", "aa_id"), with = FALSE])
fin[, in_prev := prev_ath[fin, on = c(ev_cols, round = "prev_round", aa_id = "aa_id"), .N, by = .EACHI]$N > 0]
exhib <- fin[in_prev == FALSE]
dir.create("../output/tables", showWarnings = FALSE, recursive = TRUE)
if (MAIN) fwrite(exhib, "../output/tables/exhibition_finalists_excluded.csv")
cr <- cr[!(round == "F" & paste(comp_year, comp_type, sex, discipline, aa_id) %in% exhib[, paste(comp_year, comp_type, sex, discipline, aa_id)])]
cat("exhibition-race finalists dropped:", nrow(exhib), "\n")
cr[, cell := paste(comp_year, comp_type, sex, discipline, round, sep = "_")]
# Solo reruns / time trials (a "heat" with one competitor, granted after an incident; e.g., Makwala, 2017 WC 200m;
# Zagre, 2022 WC 100m hurdles): not a heat of the round. The rerun result is a jury-granted opportunity, so it is
# treated like a qR/qJ advancement (excluded from the sample and the cutoff); the athlete's original heat result stays.
cr[, n_in_heat := .N, by = .(cell, heat)]
cr[, rerun_heat := as.integer(n_in_heat == 1 & max(heat) > 1), by = cell]
# special heats verified by hand (e.g., the rain repechage at Rio 2016, men's 110m hurdles, coded by WA as heat 6): not heats
# of the round rule; treated like solo reruns
if (file.exists("../data/verification/hand_special_heats.csv")) {
  SH <- fread("../data/verification/hand_special_heats.csv", colClasses = list(character = "discipline"))
  for (i in seq_len(nrow(SH))) cr[cell == paste(SH$comp_year[i], SH$comp_type[i], SH$sex[i], SH$discipline[i], SH$round[i], sep = "_") & heat == SH$heat[i], rerun_heat := 1L]
}
cr[, n_heats := uniqueN(heat[rerun_heat == 0]), by = cell]
# Athletes who advanced but whose result WA now lists as DQ (retroactive anti-doping annulments; 15_recover_dq_marks.R):
# treatment is defined by what happened on the day, so they are kept -- treated if they advanced as non-automatic
# qualifiers -- with their original time restored, and that time counts toward everyone else's cutoff.
# Disqualified athletes who did not advance: an in-race infraction leaves no valid time, so they are excluded (WA places
# already omit them). An athlete whose result was later annulled for doping did run that time, and on the day it
# counted toward the time qualifiers' cutoffs, so it is restored below (variant nonadv_none: not restored).
cr[, place := as.numeric(place)]
cr[, `:=`(dq_recovered = 0L, rec_place = NA_real_)]
cr[, dq_advancer := as.integer(advanced == 1 & is.na(sec) & grepl("DQ", mark_raw))]
if (file.exists("../data/clean/dq_recovered_marks.csv")) {
  rec <- fread("../data/clean/dq_recovered_marks.csv", colClasses = list(character = "wa_id"))
  rec[, discipline := as.character(discipline)]
  cr[rec, on = .(wa_id, comp_year, comp_type, discipline, round),
     `:=`(sec = fifelse(dq_advancer == 1 & !grepl("in-race", i.dq_type), i.rec_sec, sec),
          rec_place = i.rec_place, dq_recovered = as.integer(dq_advancer == 1 & !grepl("in-race", i.dq_type)),
          dq_type = i.dq_type)]
}
# Non-advancers whose result was later annulled for doping (stated by a source, or inferred because every other result
# of the athlete at the championship is also annulled): original time and place restored, so they set cutoffs and
# places as on the day. Like annulled advancers they are not observations (annul_window). Matched on aa_id, which,
# unlike wa_id, is never blank.
cr[, dq_nonadv_rec := 0L]
if (VARIANT != "nonadv_none" && file.exists("../data/clean/dq_recovered_marks_nonadv.csv")) {
  recn <- fread("../data/clean/dq_recovered_marks_nonadv.csv", colClasses = list(character = c("aa_id", "wa_id")))
  recn <- recn[grepl("anti-doping|inferred", dq_type)]
  recn[, discipline := as.character(discipline)]
  cr[recn, on = .(aa_id, comp_year, comp_type, discipline, round),
     `:=`(dq_nonadv_rec = as.integer(advanced == 0 & is.na(sec) & next_round != ""))]
  cr[recn, on = .(aa_id, comp_year, comp_type, discipline, round),
     `:=`(sec = fifelse(dq_nonadv_rec == 1L, i.rec_sec, sec), rec_place = fifelse(dq_nonadv_rec == 1L, as.numeric(i.rec_place), rec_place),
          dq_recovered = fifelse(dq_nonadv_rec == 1L, 1L, dq_recovered), dq_type = fifelse(dq_nonadv_rec == 1L, i.dq_type, dq_type))]
  cat("Annulled non-advancers with original time restored:", cr[dq_nonadv_rec == 1L, .N], "\n")
}
# in-race disqualification but started the next round (on protest/appeal): an appeal-type advancement
cr[, dq_inrace_adv := as.integer(dq_advancer == 1 & grepl("in-race", dq_type))]
have_profiles <- file.exists("../data/clean/season_bests.csv")

## ---- 1. Qualification codes ---------------------------------------------------------------------
# Advancement is taken from World Athletics (appearance in the next round). Whether an advancer was an
# automatic (Q) or time (q) qualifier is inferred from the place rule (03_parse_championships.js) and,
# where Wikipedia reports explicit markers, replaced by those markers.
cr[, wqual := NA_character_]
if (file.exists("../data/clean/wikipedia_results.csv")) {
  wp <- fread("../data/clean/wikipedia_results.csv")[wround != "F" & !is.na(wsec) & !is.na(wheat)]
  wp[, key := paste(year, type, sex, discipline, wround, wheat, wrank, sprintf("%.2f", wsec))]
  wp <- wp[, .(wq = wqual[1], nwp = .N), by = key][nwp == 1]
  cr[, key := paste(comp_year, comp_type, sex, discipline, round, heat, place, sprintf("%.2f", sec))]
  cr[wp, wqual := i.wq, on = "key"]
  # a round "has markers" if Wikipedia labels at least one advancer in it
  cr[, wp_cell := any(wqual %in% c("Q", "q", "qR", "qJ")), by = cell]
} else cr[, wp_cell := FALSE]
# Documented advancement rules (14_build_round_rules.R): k_doc automatic places per heat and q_doc time-qualifier
# places for every competition x event x round, from the WA Statistics Handbook, Olympedia and Wikipedia, checked
# against the number of athletes observed in the next round. Where a documented rule exists, it defines who is an
# automatic qualifier (place <= k_doc) and the number of time-qualifier places (q_doc).
rr <- fread("../data/clean/round_rules_documented.csv")
rr[, doc_ok := as.integer(doc_source != "none (WA inference only)" & doc_consistent %in% TRUE)]
rr[, cell := paste(year, type, sex, disc, round, sep = "_")]
cr <- merge(cr, rr[, .(cell, k_doc, q_doc, has_timeq_doc = has_timeq, doc_source, doc_ok, adv_gap)], by = "cell", all.x = TRUE)
cr[, k_use := fifelse(doc_ok %in% 1L, as.integer(k_doc), as.integer(k_auto))]
# Place within the heat, as on the day. In some championships (e.g., Athens 2004) WA's "place" is the overall rank
# in the round rather than the place in the heat, and WA's places omit athletes whose results were later annulled.
# The on-the-day order is: time, then WA's place (or the recovered original place) to respect photo-finish
# decisions in thousandths within the same hundredth.
cr[, place_is_overall := any(place > .N, na.rm = TRUE), by = .(cell, heat)]
cr[, pl_key := fifelse(dq_recovered == 1L, rec_place, place)]
# Hand verification (data/verification/, see hand_resolutions.csv for each case and its source):
#  * hand_tiebreaks.csv: photo-finish ties at 0.01 s. Where times to the thousandth are known they replace the
#    hundredth times; otherwise the athlete(s) officially ranked ahead are placed 0.001 s inside the cutoff below.
#  * hand_advancement_codes.csv: qR/qJ referee or jury advancements (excluded like other appeals), and later-
#    disqualified athletes known to have taken an automatic place (code Q, orig_place = k) whose time is lost.
TB <- if (file.exists("../data/verification/hand_tiebreaks.csv")) fread("../data/verification/hand_tiebreaks.csv", colClasses = "character") else data.table()
HC <- if (file.exists("../data/verification/hand_advancement_codes.csv")) fread("../data/verification/hand_advancement_codes.csv", colClasses = list(character = "wa_id")) else data.table()
if (nrow(TB)) for (i in seq_len(nrow(TB))) {
  t <- TB[i]; cl <- paste(t$comp_year, t$comp_type, t$sex, t$discipline, t$round, sep = "_")
  if (t$thousandths_ahead != "" && t$thousandths_behind != "" && t$athlete_behind != "") {
    cr[cell == cl & name == t$athlete_ahead, sec := as.numeric(t$thousandths_ahead)]
    cr[cell == cl & name == t$athlete_behind, sec := as.numeric(t$thousandths_behind)]
  }
}
cr[!is.na(sec), heat_place := frank(list(sec, fifelse(is.na(pl_key), 999, pl_key)), ties.method = "min"), by = .(cell, heat)]
# A restored non-advancer who would hold an automatic place but did not advance conflicts with the observed field,
# unless a hand code records the withdrawal (code Q in hand_advancement_codes.csv, e.g., Okagbare, 2021 OG 100 m).
# Such restorations are reverted and listed for checking (the list is written even when empty). The two cases this
# caught (Abeylegesse, 2009 WC 5000 m heats; Yevdokimova, 2011 WC 1500 m SF1) were handbook marks from another
# championship, now rejected in 15_recover_dq_marks.R.
nk <- function(d) paste(d$wa_id, d$comp_year, d$comp_type, d$discipline, d$round)
conf <- cr[dq_nonadv_rec == 1L & !is.na(heat_place) & !is.na(k_use) & heat_place <= k_use]
if (nrow(HC)) conf <- conf[!nk(conf) %in% nk(HC[code == "Q"])]
if (MAIN) fwrite(conf[, .(cell, heat, name, aa_id, rec_sec = sec, heat_place, k_use, dq_type)], "../data/verification/nonadv_restore_conflicts.csv")
if (nrow(conf)) {
  cat("Restored non-advancers reverted (would hold an automatic place):", nrow(conf), "\n")
  cr[conf, on = .(aa_id, cell), `:=`(sec = NA_real_, dq_recovered = 0L, dq_nonadv_rec = 0L, heat_place = NA_integer_)]
  cr[!is.na(sec), heat_place := frank(list(sec, fifelse(is.na(pl_key), 999, pl_key)), ties.method = "min"), by = .(cell, heat)]
}
# later-disqualified athletes who took an automatic place but whose time and place are lost: every athlete listed at
# or below that place in the heat moves down one (e.g., Kelli White, 2001 WC 200m SF3)
if (nrow(HC)) for (i in which(HC$code == "Q" & HC$orig_place != "")) {
  h <- HC[i]; cl <- paste(h$comp_year, h$comp_type, h$sex, h$discipline, h$round, sep = "_")
  # only when the time really is lost: if the original mark was recovered, the athlete is already ranked by it
 # (corrected: Cakir Alptekin 2012 OG and Mikhou 2017 WC 1500 m semi-finals were shifted twice)
  if (cr[cell == cl & wa_id == h$wa_id & !is.na(sec), .N] > 0) next
  cr[cell == cl & heat == as.integer(h$heat) & !is.na(heat_place) & heat_place >= as.integer(h$orig_place), heat_place := heat_place + 1L]
}
cr[, qual_final := qual]
cr[doc_ok %in% 1L & advanced == 1, qual_final := fifelse(!is.na(heat_place) & heat_place <= k_use, "AQ", "q")]
cr[doc_ok %in% 1L & advanced == 0 & !is.na(heat_place) & heat_place <= k_use, qual_final := "AQ-not-advanced"]  # e.g., withdrew
cr[!(doc_ok %in% 1L) & wp_cell == TRUE & advanced == 1 & wqual == "Q", qual_final := "AQ"]
cr[!(doc_ok %in% 1L) & wp_cell == TRUE & advanced == 1 & wqual == "q", qual_final := "q"]
cr[advanced == 1 & wqual %in% c("qR", "qJ"), qual_final := wqual]
cr[rerun_heat == 1, qual_final := "rerun"]   # solo rerun / time trial: neither an automatic place nor a time qualifier
# hand-verified advancement codes (referee/jury advancements; automatic places of athletes later disqualified)
if (nrow(HC)) {
  HC[, `:=`(comp_year = as.integer(comp_year), discipline = as.character(discipline))]
  # matched on the legacy World Athletics id; athletes without one (e.g., 1984-1992 Olympians linked through
  # Wikidata) are matched on name within the round
  HCw <- HC[wa_id != ""]; HCn <- HC[wa_id == ""]
  cr[HCw, on = .(wa_id, comp_year, comp_type, discipline, round), qual_final := fcase(i.code %in% c("qR","qJ"), i.code, i.code == "Q", "AQ", default = qual_final)]
  if (nrow(HCn)) cr[HCn, on = .(name, comp_year, comp_type, discipline, round), qual_final := fcase(i.code %in% c("qR","qJ"), i.code, i.code == "Q", "AQ", default = qual_final)]
}
if (MAIN) fwrite(cr[, .N, by = .(wp_cell, agree = (qual == "AQ") == (wqual == "Q"))][order(wp_cell)], "../output/tables/qual_code_validation.csv")

## ---- 2. Running variable ----------------------------------------------------------------------
# Sample: non-automatic finishers in rounds whose documented rule includes time-qualifier places (q_doc > 0).
# Cells without a consistent documentary rule are kept with doc_ok = 0 (provisional; inference-based) for a
# sensitivity analysis only; cells documented as place-only (q_doc = 0) are dropped entirely.
rd <- cr[round != "P" & next_round != "" & !is.na(sec) & !qual_final %in% c("AQ", "AQ-not-advanced") & comp_year != 2024]
rd <- rd[!(doc_ok %in% 1L & q_doc == 0)]
# Rounds with an advancer whose result was later annulled (dq_cell = 1) are kept in the primary sample (original
# marks restored where recovered); a sensitivity check drops them. dq_unrec = 1 marks rounds where at least one
# such mark could not be recovered (the cutoff may then be slightly misplaced; listed for hand verification).
rd[, dq_cell := as.integer(cell %in% cr[dq_advancer == 1, unique(cell)])]
rd[, dq_unrec := as.integer(cell %in% cr[dq_advancer == 1 & dq_recovered == 0 & dq_inrace_adv == 0 & !qual_final %in% c("qR", "qJ"), unique(cell)])]
# The same check also drops rounds with a non-advancer annulled for doping whose original time is unknown (no source
# gives it, or the restoration was reverted above), unless a look-up shows the athlete set no time or was slower than
# the round's fastest non-qualifier (37_nonadv_dq_lookups.R), so that the time could not have moved any cutoff.
NVF <- "../data/verification/retroactive_dq_nonadvancers.csv"
if (file.exists(NVF)) {
  nv <- fread(NVF, colClasses = "character")[grepl("anti-doping|inferred", dq_type) | verified_reason == "no source gives a time"]
  nv <- nv[!grepl("^no time|^slower|^in-race", verified_reason)]
  nv[, cell := paste(comp_year, comp_type, sex, discipline, round, sep = "_")]
  nv_unrec <- nv[!paste(aa_id, cell) %in% cr[dq_nonadv_rec == 1L, paste(aa_id, cell)], unique(cell)]
  rd[cell %in% nv_unrec, dq_unrec := 1L]
}
rd[, timeq := as.integer(advanced == 1 & qual_final == "q")]
rd[, appeal := as.integer(qual_final %in% c("qR", "qJ") | dq_inrace_adv == 1 | rerun_heat == 1)]
# Advancement by referee/jury (qR/qJ) is a different treatment: exclude those athletes from the cutoff
# AND from the estimation sample. Where Wikipedia has no marker, a non-automatic advancer who is slower
# than the fastest non-advancing non-automatic finisher cannot have advanced on time -> presumed appeal.
rd[, fastest_nonadv := suppressWarnings(min(sec[advanced == 0])), by = cell]
rd[, appeal_doc := appeal]   # documented: a qR/qJ marker (Wikipedia or hand code), an in-race DQ reinstated, or a rerun
rd[timeq == 1 & is.finite(fastest_nonadv) & sec > fastest_nonadv, `:=`(appeal = 1L, timeq = 0L)]
rd[, appeal_presumed := as.integer(appeal == 1 & appeal_doc == 0)]
# Sensitivity (variant appeal_timeq): presumed appeal advancers are treated as time qualifiers, in the cutoffs and as
# observations
if (VARIANT == "appeal_timeq") rd[appeal_presumed == 1, `:=`(appeal = 0L, timeq = 1L)]
rd[appeal == 1, timeq := 0L]
if (MAIN) {
  fwrite(rd[appeal == 1, .(comp_year, comp_type, sex, discipline, round, heat, place, name, mark_raw, wqual)],
         "../output/tables/appeal_advancers_excluded.csv")
  fwrite(rd[appeal_doc == 1 | appeal_presumed == 1, .(comp_year, comp_type, sex, discipline, round, heat, place, name, mark_raw, wqual,
            basis = fifelse(appeal_doc == 1, fcase(rerun_heat == 1, "documented: solo rerun", dq_inrace_adv == 1, "documented: in-race DQ reinstated", default = "documented: qR/qJ marker or hand code"),
                            "presumed: slower than a non-advancing non-automatic finisher"))],
         "../output/tables/appeal_exclusions_split.csv")
}
# number of time-qualifier places: the documented q where available, otherwise the observed number of time
# qualifiers (provisional cells)
rd[, nslots := fifelse(doc_ok %in% 1L, as.integer(q_doc), as.integer(sum(timeq))), by = cell]
# A tie for the last automatic place in a heat qualifies every tied athlete automatically and costs one time place
# per extra automatic qualifier (ADVANCEMENT_RULES.md). Hand-verified rules already state the effective number of
# time places, so the adjustment applies only to rounds whose rule comes from another source.
xa <- cr[!is.na(heat_place) & rerun_heat == 0 & !is.na(k_use), .(extra = max(0L, sum(heat_place <= k_use[1]) - k_use[1])), by = .(cell, heat)][
  , .(extra_auto = sum(extra)), by = cell]
rd <- merge(rd, xa, by = "cell", all.x = TRUE); rd[is.na(extra_auto), extra_auto := 0L]
# The lost place is applied only when the observed advancers confirm it: if as many athletes advanced on time as the
# published rule allows (e.g., 1999 WC men's 100m heats, 2003 WC women's 100m hurdles semis), the tie added a place instead.
rd[, n_timeq_obs := sum(timeq), by = cell]
rd[doc_ok %in% 1L & doc_source != "Hand verification" & extra_auto > 0, nslots := pmin(nslots, pmax(n_timeq_obs, nslots - extra_auto))]
if (MAIN) fwrite(unique(rd[doc_ok %in% 1L & extra_auto > 0, .(cell, doc_source, q_doc, extra_auto, nslots)]), "../output/tables/auto_place_ties.csv")
# Ties at the cutoff (same time to 0.01 s), ordered by the places the sources report (20_resolve_ties.R): athletes
# placed behind get 0.001 s per level, so they fall just outside the cutoff; true ties (same place) stay tied.
if (file.exists("../data/verification/tie_resolutions.csv")) {
  TR <- fread("../data/verification/tie_resolutions.csv")[, .(cell = paste(comp_year, comp_type, sex, discipline, round, sep = "_"), name, tie_level = level)]
  rd <- merge(rd, TR, by = c("cell", "name"), all.x = TRUE)
  rd[, sec_untied := sec]
  rd[!is.na(tie_level) & tie_level > 1, sec := sec + 0.001 * (tie_level - 1L)]
}
rd <- rd[nslots > 0]
rd <- rd[nslots > 0]
# leave-one-out cutoff: the nslots-th fastest time among OTHER non-automatic finishers (appeal advancers excluded)
loo_cut <- function(sec, appeal, nslots){
  n <- length(sec); out <- numeric(n)
  for (i in seq_len(n)) {
    others <- sort(sec[-i][appeal[-i] == 0])
    out[i] <- if (length(others) >= nslots[1]) others[nslots[1]] else Inf
  }
  out
}
rd[, cutoff := loo_cut(sec, appeal, nslots), by = cell]
# cutoff before any tie ordering, for 20_resolve_ties.R (which must see the ties as reported)
if (!"sec_untied" %in% names(rd)) rd[, sec_untied := sec]
rd[, cutoff_untied := loo_cut(sec_untied, appeal, nslots), by = cell]
# audit files for hand verification of advancement (16_hand_check_advancement.R): all non-automatic finishers with
# their cutoffs (appeal advancers included), and every athlete in a round with its qualification coding
if (MAIN) fwrite(rd, "../data/clean/audit_nonautomatic.csv")
if (MAIN) fwrite(cr[comp_year != 2024 & round != "P" & next_round != ""], "../data/clean/audit_all_finishers.csv")
rd <- rd[is.finite(cutoff) & appeal == 0]
rd[, `:=`(gap_sec = sec - cutoff, r_pct = 100 * (sec - cutoff) / cutoff)]
rd[, tie_resolved := 0L]
# ties at the cutoff resolved by official ranking or by the tie rule (all tied athletes advanced) without usable
# thousandths: the athlete(s) ranked ahead are placed 0.001 s inside their cutoff
if (nrow(TB)) for (i in seq_len(nrow(TB))) {
  t <- TB[i]; if (t$thousandths_ahead != "" && t$thousandths_behind != "" && t$athlete_behind != "") next
  cl <- paste(t$comp_year, t$comp_type, t$sex, t$discipline, t$round, sep = "_")
  who <- trimws(strsplit(t$athlete_ahead, ";")[[1]])
  rd[cell == cl & name %in% who & abs(gap_sec) < 1e-6, `:=`(gap_sec = -0.001, r_pct = 100 * -0.001 / cutoff, tie_resolved = 1L)]
}
rsd <- cr[!is.na(sec), .(round_sd = IQR(sec) / 1.349, round_med = median(sec)), by = cell]
rd <- merge(rd, rsd, by = "cell")
rd[, r_sd := gap_sec / round_sd]
rd[, `:=`(x_pct = -r_pct, x_sd = -r_sd, x_sec = -gap_sec)]   # positive = faster than the cutoff
rd[, D := as.integer(advanced == 1)]
rd[, above := as.integer(x_pct > 0)]
rd[, first_heat := as.integer(heat == 1)]
rd[, last_heat := as.integer(heat == n_heats)]
rd[, pre_final := as.integer(next_round == "F")]
rd[, event_group := fcase(discipline %in% c("100m", "200", "400", "100H", "110H", "400H"), "Sprints/hurdles",
                          discipline %in% c("800", "1500"), "Middle distance", default = "Long distance")]

## ---- 3. Outcomes observable in the championship data (available for every athlete) -------------
apps <- cr[, .(reached_final = max(as.integer(round == "F"))), by = .(aa_id, comp_year, comp_type, comp_date, discipline)]
champs <- unique(cr[, .(comp_year, comp_type, comp_date)])
setkey(apps, aa_id)
glob <- function(a, d, t, cdate){
  ap <- apps[.(a)]
  later <- ap[comp_date > cdate & comp_year <= t + H]
  nxt <- champs[comp_date > cdate][order(comp_date)][1]
  list(glob_h = uniqueN(later[, paste(comp_year, comp_type)]),
       glob_avail_h = champs[comp_date > cdate & comp_year <= t + H, .N],
       glob_disc_h = uniqueN(later[discipline == d, paste(comp_year, comp_type)]),
       final_later_h = as.integer(any(later$reached_final == 1)),
       final_later_disc_h = as.integer(any(later[discipline == d]$reached_final == 1)),
       # missing (not 0) when the next global championship is not yet in our data (athletes at the 2025 World Championships)
       glob_next = if (is.na(nxt$comp_year)) NA_integer_ else as.integer(nrow(ap[comp_year == nxt$comp_year & comp_type == nxt$comp_type]) > 0),
       glob_all = uniqueN(ap[comp_date > cdate, paste(comp_year, comp_type)]),
       n_prev_champs = uniqueN(ap[comp_date < cdate, paste(comp_year, comp_type)]),
       # reached a global final (any event) at an earlier championship in our data (1983 on; earlier finals unobserved)
       prior_final = as.integer(any(ap[comp_date < cdate]$reached_final == 1)),
       first_champ_year = min(ap$comp_year))
}
g <- rd[, glob(aa_id, discipline, comp_year, comp_date), by = .(aa_id, discipline, comp_year, comp_type, round_ord, cell, comp_date)]
rd <- merge(rd, g, by = c("aa_id", "discipline", "comp_year", "comp_type", "round_ord", "cell", "comp_date"))
rd[, glob_share_h := glob_h / glob_avail_h]
rd[, years_since_first_champ := comp_year - first_champ_year]

## ---- 4. Season-best outcomes (require athlete profiles) ---------------------------------------
if (have_profiles) {
  sb <- fread("../data/clean/season_bests.csv", colClasses = list(character = "aa_id"))
  act <- fread("../data/clean/active_years.csv", colClasses = list(character = "aa_id"))
  ath <- fread("../data/clean/athletes.csv", colClasses = list(character = "aa_id"))
  sb[, sb_date := as.IDate(sb_date)]
  sbo <- sb[indoor == FALSE & !is.na(season)]; sbo[, `:=`(score = as.numeric(score), listpos = as.numeric(listpos), num = as.numeric(num))]
 # Indoor marks (user decision). WA profiles do not flag indoor performances (the venue carries "(i)"),
  # and season's-best progressions mix indoor and outdoor marks; separately named "... Short Track" disciplines are
  # indoor too. All indoor marks are kept, for persistence and for the performance outcomes, and short-track
  # disciplines are pooled with the corresponding outdoor event.
  sbo[discipline == "", discipline := NA_character_]          # non-study disciplines are stored as ""
  nm2code <- unique(sbo[!is.na(discipline), .(discipline_name, discipline)])[!duplicated(discipline_name)]
  sbo[is.na(discipline) & grepl(" Short Track$", discipline_name),
      discipline := nm2code$discipline[match(sub(" Short Track$", "", discipline_name), nm2code$discipline_name)]]
  # Points. Every mark in a study event, indoors or out, is scored on the official World Athletics outdoor scoring
  # tables (2025 edition; 24_parse_scoring_tables.R): a mark gets the highest points value whose listed time it equals
  # or beats. This reproduces WA's own scores for outdoor marks (exactly, except WA's headwind bonus in the sprints)
  # and avoids WA's treatment of indoor marks (0 points on oversized tracks; separate short-track tables). Marks in
  # other disciplines keep WA's score.
  tabs <- fread("../data/clean/scoring_tables_running.csv"); setkey(tabs, sex, event, sec)
  tpts <- function(s, e, x) { p <- tabs[.(s, e, x), on = .(sex, event, sec), roll = -Inf, x.points]
    as.numeric(fifelse(is.na(p) & !is.na(x) & e %in% tabs$event, 0L, p)) }      # slower than the 1-point time: 0
  sx_map <- unique(cr[, .(aa_id, sex)])[!duplicated(aa_id)]
  sbo <- merge(sbo, sx_map, by = "aa_id", all.x = TRUE)
  sbo[, score_wa := score]
  # Hand-timed marks (mark ends in "h"; mostly 1970s-1980s and minor meetings) are converted to electronic-equivalent
  # times before scoring and before every time-based outcome, by the conventional adjustment: +0.24 s in the 100 m,
  # 200 m and sprint hurdles, +0.14 s in the 400 m and 400 m hurdles, none from 800 m up. Variants: ht_none (as
  # recorded), ht_drop (hand-timed study-event marks dropped). Marks in non-study disciplines keep WA's score.
  ht_add <- c("100m" = 0.24, "200" = 0.24, "100H" = 0.24, "110H" = 0.24, "400" = 0.14, "400H" = 0.14)
  sbo[is.na(hand_timed), hand_timed := FALSE]
  if (VARIANT == "ht_drop") sbo <- sbo[!(hand_timed & !is.na(discipline))]
  if (VARIANT != "ht_none") sbo[hand_timed & discipline %in% names(ht_add), num := num + ht_add[discipline]]
  sbo[!is.na(discipline) & discipline %in% tabs$event & !is.na(num) & !is.na(sex), score := tpts(sex, discipline, num)]
  # Variant indoor_wa: indoor marks in the study events take WA's own score (its short-track tables; 0 on oversized tracks)
  if (VARIANT == "indoor_wa") sbo[!is.na(discipline) & indoor_venue %in% TRUE, score := score_wa]
  season_lvl <- sbo[, .(max_score = suppressWarnings(max(score, na.rm = TRUE)),
                        min_listpos = suppressWarnings(min(listpos, na.rm = TRUE))), by = .(aa_id, season)]
  season_lvl[!is.finite(max_score), max_score := NA]; season_lvl[!is.finite(min_listpos), min_listpos := NA]
  act[, any_result := 1L]
  season_lvl <- merge(season_lvl, unique(act), by = c("aa_id", "season"), all = TRUE)
  season_lvl[is.na(any_result), any_result := 1L]
  thr <- function(s, l, pts, lp) as.integer((!is.na(s) & s >= pts) | (!is.na(l) & l <= lp))
  season_lvl[, `:=`(intl_1100 = thr(max_score, min_listpos, 1100, 200),
                    intl_1050 = thr(max_score, min_listpos, 1050, 500),
                    intl_1150 = thr(max_score, min_listpos, 1150, 100),
                    intl_pts1100 = thr(max_score, NA, 1100, -1))]
  dsb <- sbo[!is.na(discipline) & !is.na(num), .(aa_id, discipline, season, num, score, sb_date)]
  chm <- cr[!is.na(sec), .(aa_id, discipline, comp_year, comp_type, round_ord, sec)]
  setkey(dsb, aa_id, discipline); setkey(season_lvl, aa_id); setkey(chm, aa_id, discipline)
  outc <- function(a, d, t, cdate, rord, ctype){
    s <- dsb[.(a, d), nomatch = 0L]
    pre <- c(s[season < t, num], s[season == t & !is.na(sb_date) & sb_date < cdate, num],
             chm[.(a, d), nomatch = 0L][comp_year == t & comp_type == ctype & round_ord <= rord, sec])
    pre_pb <- if (length(pre)) min(pre) else NA_real_
    # Pre-race best (for covariates): the same marks but excluding the championship race itself, whose time
    # determines the running variable; a covariate built on it would not be pre-determined.
    pre_ex <- c(s[season < t, num], s[season == t & !is.na(sb_date) & sb_date < cdate, num],
                chm[.(a, d), nomatch = 0L][comp_year == t & comp_type == ctype & round_ord < rord, sec])
    pre_pb_excl <- if (length(pre_ex)) min(pre_ex) else NA_real_
    # Strictly pre-championship best (a check on the outcomes): no round of this championship. The profiles hold one
    # season's best per season, so if that best came at or after the championship, season t contributes nothing.
    pre_st <- c(s[season < t, num], s[season == t & !is.na(sb_date) & sb_date < cdate, num])
    pre_pb_strict <- if (length(pre_st)) min(pre_st) else NA_real_
    ps <-c(s[season < t, score], s[season == t & !is.na(sb_date) & sb_date < cdate, score])
    pre_score <- if (length(ps) && any(!is.na(ps))) max(ps, na.rm = TRUE) else NA_real_
    post <- s[season > t & season <= t + H]; postall <- s[season > t]
    sl <- season_lvl[.(a), nomatch = 0L]
    slh <- sl[season > t & season <= t + H]
    list(pre_pb = pre_pb, pre_pb_excl = pre_pb_excl, pre_pb_strict = pre_pb_strict, pre_score = pre_score,
         n_prior_seasons = uniqueN(s[season < t, season]),
         first_season = if (nrow(sl)) min(sl$season) else NA_integer_,
         improve_h = as.integer(nrow(post) > 0 && !is.na(pre_pb) && min(post$num) < pre_pb),
         improve_any = as.integer(nrow(postall) > 0 && !is.na(pre_pb) && min(postall$num) < pre_pb),
         improve_t1 = as.integer(nrow(s[season == t + 1]) > 0 && !is.na(pre_pb) && min(s[season == t + 1, num]) < pre_pb),
         best_post_h = if (nrow(post)) min(post$num) else NA_real_,
         best_post_score_h = if (nrow(post) && any(!is.na(post$score))) max(post$score, na.rm = TRUE) else NA_real_,
         disc_seasons_h = uniqueN(post$season),
         persist_h = sum(slh$intl_1100), persist_h_1050 = sum(slh$intl_1050), persist_h_1150 = sum(slh$intl_1150),
         persist_h_pts = sum(slh$intl_pts1100), persist_h_any = sum(slh$any_result),
         active_t1 = as.integer(any(slh$season == t + 1 & slh$intl_1100 == 1)),
         persist_all = sum(sl[season > t, intl_1100]),
         persist_h_rel = if (is.na(pre_pb)) NA_integer_ else uniqueN(post[num <= pre_pb * 1.03, season]))
  }
  prof_ids <- ath$aa_id
  o <- rd[aa_id %in% prof_ids, outc(aa_id, discipline, comp_year, comp_date, round_ord, comp_type),
          by = .(aa_id, discipline, comp_year, comp_type, round_ord, cell)]
  rd <- merge(rd, o, by = c("aa_id", "discipline", "comp_year", "comp_type", "round_ord", "cell"), all.x = TRUE)
  rd[, has_profile := as.integer(aa_id %in% prof_ids)]
  # Covariates use the pre-race best (excluding the championship race, which determines the running variable): its
  # points on the outdoor tables, and its distance from the cutoff. Missing where the athlete has no earlier mark in
  # the event. The outcomes compare the best later time with the pre-championship best INCLUDING the race.
  rd[, pre_score := fifelse(is.na(pre_pb_excl), NA_real_, tpts(sex, discipline, pre_pb_excl))]
  rd[, `:=`(pct_change_h = 100 * (pre_pb - best_post_h) / pre_pb,
            score_change_h = fifelse(is.na(best_post_h) | is.na(pre_pb), NA_real_,
                                     tpts(sex, discipline, best_post_h) - tpts(sex, discipline, pre_pb)))]
  # Checks on the baseline: excluding the focal race (earlier rounds of the championship still count), and strictly
  # before the championship (no round of it counts)
  rd[, `:=`(pct_change_h_ex = 100 * (pre_pb_excl - best_post_h) / pre_pb_excl,
            pct_change_h_st = 100 * (pre_pb_strict - best_post_h) / pre_pb_strict,
            improve_h_ex = fifelse(is.na(pre_pb_excl) | is.na(improve_h), NA_integer_, as.integer(!is.na(best_post_h) & best_post_h < pre_pb_excl)),
            improve_h_st = fifelse(is.na(pre_pb_strict) | is.na(improve_h), NA_integer_, as.integer(!is.na(best_post_h) & best_post_h < pre_pb_strict)),
            focal_sets_pb = fifelse(is.na(pre_pb), NA_integer_, as.integer(is.na(pre_pb_excl) | pre_pb < pre_pb_excl)))]
  rd[, career_years := pmax(comp_year - first_season, 0)]
  rd[, pb_gap_pct := 100 * (pre_pb_excl - cutoff) / cutoff]
} else rd[, has_profile := 0L]

## ---- 5. Covariates and sample flags ------------------------------------------------------------
rd[, dob_d := as.IDate(dob, format = "%d-%m-%Y")]
rd[is.na(dob_d) & grepl("^XX-XX-\\d{4}$", dob), dob_d := as.IDate(paste0(substr(dob, 7, 10), "-07-01"))]
rd[, age := as.numeric(comp_date - dob_d) / 365.25]
rd[, age2 := age^2]
if (!"career_years" %in% names(rd)) rd[, career_years := NA_real_]
rd[, career_stage := fcase(career_years <= 4, "Early career (0-4 yrs)", career_years <= 8, "Mid career (5-8 yrs)",
                           career_years > 8, "Late career (9+ yrs)")]
rd[, followup_ok := as.integer(comp_year + H <= LAST_SEASON)]
# one-season outcomes need season t+1 to be complete
for (v in intersect(c("active_t1", "improve_t1"), names(rd))) rd[comp_year + 1L > LAST_SEASON, (v) := NA]
rd[, female := as.integer(sex == "F")]
rd[, decade := 10 * (comp_year %/% 10)]
# Observation flags for the estimation samples (the athletes stay in the data and keep setting cutoffs and places):
# * annul_window: the athlete's result at this championship was later annulled for doping. World Athletics deletes
#   annulled marks from profiles, and for every such athlete the annulment period reaches over the outcome window, so
#   their outcomes are missing rather than zero. They are excluded as observations (main specification).
rd[, annul_window := as.integer(dq_recovered %in% 1L)]
# * sanctioned: ever sanctioned for doping, from our own annulment records (any championship) or a hand-checked match
#   in the public sanctions lists (25_build_sanctions.R). Used only for a sensitivity check (outcomes only).
dope_ids <- if (file.exists("../data/verification/retroactive_dq_advancers.csv"))
  fread("../data/verification/retroactive_dq_advancers.csv", colClasses = "character")[grepl("anti-doping|inferred", dq_type), aa_id] else character()
san_ids <- if (file.exists("../data/verification/hand_sanction_matches.csv"))
  fread("../data/verification/hand_sanction_matches.csv", colClasses = "character")[decision == "accept", aa_id] else character()
zz <- function(x) sub("^0+", "", x)
rd[, sanctioned := as.integer(zz(aa_id) %in% zz(c(dope_ids, san_ids)))]
# * hand_cell: a round with a logged hand resolution (hand_resolutions.csv); rule_exact: the documented rule matches the
#   observed number of advancers exactly (or is hand-verified)
HR <- fread("../data/verification/hand_resolutions.csv", colClasses = "character")
rd[, hand_cell := as.integer(cell %in% HR[, paste(comp_year, comp_type, sex, discipline, round, sep = "_")])]
rd[, rule_exact := as.integer(doc_source %in% "Hand verification" | adv_gap %in% 0)]
fwrite(rd, if (MAIN) "../data/clean/rd_analysis.csv" else sprintf("../data/clean/rd_analysis_%s.csv", VARIANT))
cat("RD rows:", nrow(rd), "; pre-final first-heat:", rd[pre_final == 1 & first_heat == 1, .N],
    "; with profile:", rd[pre_final == 1 & first_heat == 1, sum(has_profile)], "\n")
print(rd[, .(N = .N, share_timeq = mean(timeq), appeal = sum(appeal), wp_cells = mean(wp_cell)), by = .(round, pre_final)])
print(rd[pre_final == 1 & first_heat == 1, .(N = .N, cells = uniqueN(cell)), by = .(doc_ok, doc_source)])
print(rd[pre_final == 1 & first_heat == 1, .(N = .N, cells = uniqueN(cell), recovered_dq_obs = sum(dq_recovered), mismatch = mean((x_pct > 0) != (D == 1))), by = .(doc_ok, dq_cell, dq_unrec)])
