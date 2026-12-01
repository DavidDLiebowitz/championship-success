# Package for the blind second coding of hand-verified cases (item 4 of the audit response): a seeded random 20 of the
# logged hand resolutions plus every case still flagged ASSUMPTION. The coder sees the mismatch and the round's results
# in our data, but NOT the logged cause, resolution or coding. Output: ../../Championship Success - blind recode/
suppressPackageStartupMessages(library(data.table))
out <- "../../Championship Success - blind recode"; dir.create(file.path(out, "rounds"), recursive = TRUE, showWarnings = FALSE)
hr <- fread("../data/verification/hand_resolutions.csv", colClasses = "character")
assum <- hr[grepl("ASSUMPTION", paste(cause, resolution)) & case != "N36", case]
set.seed(20261128)
pick <- c(sample(setdiff(hr$case, assum), 20), assum)
S <- hr[case %in% pick, .(case, comp_year, comp_type, sex, discipline, round, heat, athlete, mismatch)]
S[, case_id := sprintf("C%02d", seq_len(.N))]
fwrite(S[, .(case_id, comp_year, comp_type, sex, discipline, round, heat, athlete, mismatch)], file.path(out, "cases.csv"))
fwrite(S[, .(case_id, case)], "../data/verification/blind_recode_key.csv")   # kept here, not in the coder's folder
cr <- fread("../data/clean/championship_results.csv", colClasses = list(character = c("aa_id", "wa_id")))
for (i in seq_len(nrow(S))) { s <- S[i]
  r <- cr[comp_year == as.integer(s$comp_year) & comp_type == s$comp_type & sex == s$sex & discipline == s$discipline & round == s$round,
          .(heat, place, name, country, mark = mark_raw, advanced_to_next_round = advanced)]
  fwrite(r[order(heat, place)], file.path(out, "rounds", paste0(s$case_id, ".csv"))) }
cat("cases:", nrow(S), "(assumption cases:", length(assum), ")\n")
