# Hand-check list: every athlete whose observed advancement disagrees with the documented qualification rule.
#   A  Non-automatic finisher FASTER than her leave-one-out cutoff who did NOT advance  ("should have advanced")
#   B1 Non-automatic finisher SLOWER than her cutoff who DID advance                    ("should not have advanced")
#   B2 Non-automatic finisher who advanced with a time exactly EQUAL to her cutoff      (tie at 0.01 s; usually a
#      photo-finish decision in thousandths -- listed for completeness)
#   C  Athlete placed within the automatic places (first k in her heat) who did NOT advance (e.g., withdrew, DQ)
#   D  Advancer excluded from the sample and cutoffs as a non-time advancement: presumed referee/jury decision
#      (non-automatic advancer slower than a non-advancer), solo rerun, or in-race DQ advanced on protest
# Scope: all rounds in the analysis (documented rule with time-qualifier places; Paris 2024 excluded).
# Output: data/verification/hand_check_advancement.csv (verifier columns are preserved when the list is rebuilt).
suppressPackageStartupMessages(library(data.table))
setwd(file.path(dirname(normalizePath(sub("--file=", "", grep("--file=", commandArgs(FALSE), value = TRUE)))), ".."))
na <- fread("data/clean/audit_nonautomatic.csv", colClasses = list(character = c("aa_id","wa_id")), encoding = "UTF-8")
af <- fread("data/clean/audit_all_finishers.csv", colClasses = list(character = c("aa_id","wa_id")), encoding = "UTF-8")
na <- na[doc_ok == 1]; af <- af[doc_ok == 1 & q_doc > 0]
na[, x_pct := -100 * (sec - cutoff) / cutoff]
na[, D := as.integer(advanced == 1)]
na[, `:=`(first_heat = as.integer(heat == 1), pre_final = as.integer(next_round == "F"))]

# context: the round's non-automatic finishers around the time-qualifying boundary (fastest nslots + 3)
ctx <- na[appeal == 0 & !is.na(sec)][order(sec), .(boundary = paste(head(sprintf("%d. %s %s%s", seq_len(.N), name, mark_raw,
          fifelse(advanced == 1, " (adv)", "")), nslots[1] + 3), collapse = "; ")), by = cell]
# full heat order for automatic-place cases
hord <- af[!is.na(heat_place)][order(heat_place), .(heat_order = paste(sprintf("%d. %s %s%s", heat_place, name, mark_raw,
          fifelse(advanced == 1, " (adv)", "")), collapse = "; ")), by = .(cell, heat)]

base <- function(d) d[, .(comp_year, comp_type, sex, discipline, round, next_round, heat, wa_place = place, heat_place,
                          name, wa_id, mark_raw, sec, advanced, rule = paste0(k_use, "+", q_doc), doc_source, n_heats,
                          cutoff = if ("cutoff" %in% names(d)) round(cutoff, 2) else NA_real_,
                          margin_sec = if ("cutoff" %in% names(d)) round(cutoff - sec, 2) else NA_real_,
                          margin_pct = if ("x_pct" %in% names(d)) round(x_pct, 3) else NA_real_,
                          in_primary = as.integer(first_heat == 1 & pre_final == 1),
                          dq_round = dq_cell, dq_unrecovered = dq_unrec, cell)]
A  <- base(na[appeal == 0 & is.finite(cutoff) & x_pct > 0 & D == 0])[, category := "A: faster than cutoff, did not advance"]
B1 <- base(na[appeal == 0 & is.finite(cutoff) & x_pct < 0 & D == 1])[, category := "B1: slower than cutoff, advanced"]
B2 <- base(na[appeal == 0 & is.finite(cutoff) & x_pct == 0 & D == 1])[, category := "B2: equal to cutoff (tie), advanced"]
Dd <- base(na[appeal == 1])[, category := fcase(na[appeal == 1]$rerun_heat == 1, "D: solo rerun (excluded)",
                                                 na[appeal == 1]$dq_inrace_adv == 1, "D: in-race DQ advanced on protest (excluded)",
                                                 na[appeal == 1]$qual_final %in% c("qR","qJ"), "D: marked qR/qJ (excluded)",
                                                 default = "D: presumed referee/jury advancement (excluded)")]
af[, `:=`(cutoff = NA_real_, x_pct = NA_real_, first_heat = as.integer(heat == 1), pre_final = as.integer(next_round == "F"))]
if (!"dq_cell" %in% names(af)) af[, `:=`(dq_cell = NA_integer_, dq_unrec = NA_integer_)]
C  <- base(af[qual_final == "AQ-not-advanced"])[, category := "C: automatic place, did not advance"]
L <- rbindlist(list(A, B1, B2, C, Dd), fill = TRUE)
L <- merge(L, ctx, by = "cell", all.x = TRUE)
L <- merge(L, hord, by = c("cell", "heat"), all.x = TRUE)
L[, possible_reason := fcase(
  dq_unrecovered == 1, "round has a later-disqualified advancer whose original time is not recovered (cutoff may be off)",
  category == "B2: equal to cutoff (tie), advanced", "tie at 0.01 s resolved in thousandths",
  dq_round == 1, "round has a later-disqualified advancer (original time restored)",
  default = "")]
L[, `:=`(verified_status = "", verified_correction = "", verified_source = "", verifier_notes = "")]
L[, ord := match(substr(category, 1, 2), c("A:", "B1", "C:", "D:", "B2"))]
L[, ord := NULL]
setcolorder(L, c("category", "in_primary", "comp_year", "comp_type", "sex", "discipline", "round", "next_round", "heat",
                 "wa_place", "heat_place", "name", "mark_raw", "advanced", "rule", "n_heats", "cutoff", "margin_sec", "margin_pct",
                 "possible_reason", "boundary", "heat_order", "doc_source", "dq_round", "dq_unrecovered", "wa_id", "sec", "cell"))
L[, cell := NULL]

# keep anything already entered by the verifier
F <- "data/verification/hand_check_advancement.csv"; VC <- c("verified_status","verified_correction","verified_source","verifier_notes")
if (file.exists(F)) {
  old <- fread(F, colClasses = "character")[, c("category","comp_year","comp_type","discipline","round","heat","wa_id", VC), with = FALSE]
  old <- old[Reduce(`|`, lapply(VC, function(v) get(v) != ""))]
  if (nrow(old)) {
    old[, `:=`(comp_year = as.integer(comp_year), heat = as.integer(heat))]; setnames(old, VC, paste0("old_", VC))
    L <- merge(L, old, by = c("category","comp_year","comp_type","discipline","round","heat","wa_id"), all.x = TRUE, sort = FALSE)
    for (v in VC) { o <- paste0("old_", v); i <- which(L[[v]] == "" & !is.na(L[[o]])); set(L, i, v, L[[o]][i]); L[, (o) := NULL] }
    lost <- old[!L, on = .(category, comp_year, comp_type, discipline, round, heat, wa_id)]
    if (nrow(lost)) { fwrite(lost, "data/verification/hand_check_advancement_orphaned_entries.csv")
                      cat("NOTE:", nrow(lost), "verified entries no longer match a listed case; saved to *_orphaned_entries.csv\n") }
  }
}
# sort for hand verification: competition (year, WC/OG), then event (by distance), sex, round, heat, category
EVO <- c("100m","200","400","800","1500","3000","5000","10000","100H","110H","400H","3000SC")
L[, `:=`(o_ev = match(as.character(discipline), EVO), o_rd = match(round, c("P","H","QF","SF")), o_ty = match(comp_type, c("WC","OG")))]
setorder(L, comp_year, o_ty, o_ev, sex, o_rd, heat, category, -sec); L[, c("o_ev","o_rd","o_ty") := NULL]
fwrite(L, F)
cat("Hand-check list:", nrow(L), "athlete-rounds\n")
print(L[, .(all_rounds = .N, primary_sample = sum(in_primary)), by = category])
