# Build the self-contained data-provenance audit package.
#
# Merges the hand-written step descriptions (docs/audit/provenance_steps.json) with live counts from the data and
# with every hand-check record, and writes them to a folder OUTSIDE the project, so that an independent reviewer
# (a separate Claude session) can assess the procedures without access to the project:
#   <out>/data_provenance_manifest.json   machine-readable manifest (steps + counts + records)
#   <out>/AUDIT_BRIEF.md                   instructions for the reviewer (copied from docs/audit/AUDIT_BRIEF.md)
# Run from code/ after the final rebuild (07-10):  Rscript 30_build_audit_package.R [output folder]
# Default output folder: docs/audit/package/ (the audited version stays in Papers/Championship Success - data audit/)
suppressPackageStartupMessages({ library(data.table); library(jsonlite) })
args <- commandArgs(trailingOnly = TRUE)
out_dir <- if (length(args)) args[1] else "../docs/audit/package"
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

rd_csv <- function(f, ...) if (file.exists(f)) fread(f, colClasses = "character", ...) else data.table()
spec <- fromJSON("../docs/audit/provenance_steps.json", simplifyVector = FALSE)

## ---- Counts -------------------------------------------------------------------------------------------
cr <- fread("../data/clean/championship_results.csv", colClasses = list(character = "aa_id"))
rr <- fread("../data/clean/round_rules_documented.csv")[type != "OG" | year != 2024]
rd <- fread("../data/clean/rd_analysis.csv", colClasses = list(character = "aa_id"))
prof_files <- list.files("../data/raw/profiles", pattern = "\\.json$", full.names = TRUE)
prof_missing <- prof_files[vapply(prof_files, function(f) grepl('"missing":true', readChar(f, min(200, file.info(f)$size))), logical(1))]
perr <- if (file.exists("../data/raw/profile_errors.csv")) fread("../data/raw/profile_errors.csv", header = FALSE, colClasses = "character",
          col.names = c("aa_id", "slug", "error", "time")) else data.table(aa_id = character())
slugs <- fread("../data/clean/athlete_slugs.csv", colClasses = "character")
# errors not since resolved: one row per athlete (each failed attempt is logged), with the number of attempts
perr_open <- perr[!aa_id %in% sub("\\.json$", "", basename(prof_files)), .(slug = slug[1], attempts_logged = .N, last_attempt = max(time)), by = aa_id]
exhib <- rd_csv("../output/tables/exhibition_finalists_excluded.csv")
tabs <- rd_csv("../data/clean/scoring_tables_running.csv")
dq <- rd_csv("../data/verification/retroactive_dq_advancers.csv")[comp_year != "2024"]
tb <- rd_csv("../data/verification/hand_tiebreaks.csv")
hr <- rd_csv("../data/verification/hand_resolutions.csv")
appeal <- rd_csv("../output/tables/appeal_advancers_excluded.csv")
first_obs <- function(d) d[order(comp_date, as.IDate(date, format = "%d-%m-%Y"), round_ord, discipline)][, .SD[1], by = aa_id]
r <- rd[doc_ok == 1]
r[, mm := (x_pct > 0 & D == 0) | (x_pct < 0 & D == 1)]
r[x_pct == 0, mm := uniqueN(D) > 1 & D == 1, by = .(cell, sec)]
samp <- list(primary = r[pre_final == 1 & first_heat == 1], all_heats_pre_final = r[pre_final == 1],
             first_heat_all_rounds = r[first_heat == 1], all_heats_all_rounds = r)
counts <- list(
  n_championships = uniqueN(cr[, paste(comp_year, comp_type)]),
  n_results = nrow(cr), n_athletes = uniqueN(cr$aa_id),
  n_results_excl_paris2024 = nrow(cr[comp_year != 2024]), n_athletes_excl_paris2024 = uniqueN(cr[comp_year != 2024]$aa_id),
  n_exhibition_finalists_dropped = nrow(exhib), n_scoring_table_rows = nrow(tabs),
  n_olympedia_athletes = nrow(rd_csv("../data/clean/olympedia_wa_links.csv")),
  n_hand_olympedia_links = nrow(rd_csv("../data/verification/hand_olympedia_links.csv")),
  n_athletes_without_wa_id = uniqueN(cr[grepl("^OLY", aa_id), aa_id]),   # unlinked 1984-92 Olympians: no WA page to request
  n_athletes_to_profile = nrow(slugs), n_profiles_saved = length(prof_files) - length(prof_missing),
  n_profiles_missing = length(prof_missing), n_profile_errors = nrow(perr_open),
  n_rule_cells = nrow(rr), rule_cells_by_source = as.list(table(rr$doc_source)),
  n_rule_exact = sum(rr$adv_gap == 0, na.rm = TRUE), n_rule_timeq = sum(rr$has_timeq %in% c(TRUE, 1)),
  n_rule_placeonly = sum(!rr$has_timeq %in% c(TRUE, 1)), n_rule_hand_verified = sum(!is.na(rr$hv_k)),
  n_appeal_excluded = nrow(appeal),
  n_hand_tiebreaks = nrow(tb), tiebreaks_by_basis = as.list(table(sub(" \\(.*", "", tb$basis))),
  n_dq_advancers = nrow(dq), n_dq_recovered = sum(dq$recovered == "TRUE"), n_dq_unrecovered = sum(dq$recovered != "TRUE"),
  n_primary = nrow(first_obs(samp$primary)), n_primary_followup = nrow(first_obs(samp$primary)[followup_ok == 1]),
  mismatches_by_sample = lapply(samp, function(d) list(athlete_rounds = nrow(d), mismatches = sum(d$mm, na.rm = TRUE))),
  n_hand_resolutions = nrow(hr))
for (i in seq_along(spec$steps)) { k <- unlist(spec$steps[[i]]$count_keys)
  if (length(k)) spec$steps[[i]]$counts <- counts[intersect(k, names(counts))]; spec$steps[[i]]$count_keys <- NULL }

## ---- Records (every hand-check decision, plus the automatic recoveries they sit alongside) -----------------
set.seed(20261127)
rules_hv <- rd_csv("../data/verification/hand_check_round_rules.csv")
rules_hv <- rules_hv[nzchar(verified_k) | nzchar(verified_q) | nzchar(verifier_notes)]
records <- list(
  hand_tiebreaks = tb, hand_resolutions = hr, tie_resolutions = rd_csv("../data/verification/tie_resolutions.csv"),
  hand_verified_round_rules = rules_hv,
  hand_recovered_marks = rd_csv("../data/verification/hand_recovered_marks.csv"),
  auto_recovered_marks = rd_csv("../data/verification/auto_recovered_marks.csv"),
  retroactive_dq_advancers = dq,
  retroactive_dq_nonadvancers = rd_csv("../data/verification/retroactive_dq_nonadvancers.csv")[comp_year != "2024"],
  nonadv_restore_conflicts = rd_csv("../data/verification/nonadv_restore_conflicts.csv"),
  hand_advancement_codes = rd_csv("../data/verification/hand_advancement_codes.csv"),
  hand_special_heats = rd_csv("../data/verification/hand_special_heats.csv"),
  hand_olympedia_links = rd_csv("../data/verification/hand_olympedia_links.csv"),
  olympedia_link_review = rd_csv("../data/verification/olympedia_link_review.csv"),
 profiles_deleted_2026_11_27 = if (file.exists("../data/raw/blank_profiles_deleted_2026-11-27.txt"))
 data.table(aa_id = readLines("../data/raw/blank_profiles_deleted_2026-11-27.txt")) else data.table,
  profiles_still_missing = merge(data.table(aa_id = sub("\\.json$", "", basename(prof_missing))), slugs, by = "aa_id", all.x = TRUE),
  profile_errors_open = perr_open,
  profile_sample = slugs[aa_id %in% sample(sub("\\.json$", "", basename(setdiff(prof_files, prof_missing))), 20)],
  exhibition_finalists_excluded = exhib,
  scoring_table_checkpoints = rbindlist(lapply(c(1200, 1100, 1000, 900), function(p) tabs[as.integer(points) >= p][order(as.integer(points))][, .SD[1], by = .(sex, event)][, target := p])),
  annulled_window_excluded = rd[annul_window == 1 & doc_ok == 1 & pre_final == 1 & first_heat == 1, .(name, comp_year, comp_type, sex, discipline, round, heat, x_pct, D, dq_type)],
  appeal_exclusions_split = rd_csv("../output/tables/appeal_exclusions_split.csv"),
  sanction_matches = rd_csv("../data/verification/hand_sanction_matches.csv"),
  la84_crosscheck_1984_92 = rd_csv("../data/verification/la84_crosscheck_summary.csv"),
  hand_source_screen = rd_csv("../data/verification/hand_source_screen.csv"),
  blind_recode_agreement = rd_csv("../data/verification/blind_recode_agreement.csv"),
  data_check_counts = rd_csv("../output/tables/data_check_counts.csv"))
record_notes <- list(
  hand_tiebreaks = "One row per ordered pair of tied athletes. 'basis' says whether the order rests on official thousandths, measured photo-finish images, an official ranking, or the outcome (no source distinguishes them).",
  hand_resolutions = "One row per hand-resolved advancement mismatch, with cause, resolution, coding and date.",
  hand_verified_round_rules = "Round rules set by hand (verified_k automatic places per heat, verified_q time places), with every source's rule for comparison.",
  profile_sample = "Random sample of 20 saved profiles (WA slug) for spot checks of the scraping procedure.",
  profile_errors_open = "Profiles that WA's server never returned (HTTP 500; attempts_logged counts logged failures: 29 were tried once). 62 are WA placeholder IDs (01486/01487) that WA's own results pages assign; 3 came through the Olympedia link, and for those Wikidata's working profile is merged in (duplicate profiles, C2). None is within 2.3% of any cutoff (12.4% in rounds before a final), and none is in the primary sample.",
  exhibition_finalists_excluded = "Athletes in the 2015 WC masters exhibition races (women's 400 m; men's 800 m) that WA lists as a second 'Final'; dropped because they did not run the event's preceding round.",
  scoring_table_checkpoints = "Parsed WA outdoor scoring tables (2025 edition): for each sex, event and target (1200/1100/1000/900), the slowest listed time scoring at least the target (sprint tables step by several points per 0.01 s, so the exact target may not be listed). A mark scores the highest points value whose time it equals or beats.",
  annulled_window_excluded = "Primary-sample athletes whose result at the championship was later annulled for doping: they set cutoffs and places but are not observations (their annulled marks cover the outcome window).",
  appeal_exclusions_split = "Advancers excluded as appeals: documented (marker, hand code with handbook or other source, in-race DQ reinstated, solo rerun) vs presumed (slower than a non-advancing non-automatic finisher, no document found).",
  sanction_matches = "Name + country matches between our athletes and two public sanctions lists (Wikipedia list of doping cases in athletics; AIU Global List of Ineligible Persons, 01/07/2026). Used only for a sensitivity check.",
  la84_crosscheck_1984_92 = "Cross-check of the 1984-92 Olympic rounds near the cutoff against the official reports (LA84 page text).",
  hand_source_screen = "Whether each hand entry can affect the estimates (screen) and the status of its source.",
  blind_recode_agreement = "Blind second coding (a separate Claude session without access to the project) of a seeded random 20 hand resolutions plus the remaining ASSUMPTION case, compared with the logged resolution.",
  counts = "n_results and n_athletes include Paris 2024 (outcomes only); the paper reports the *_excl_paris2024 counts.")

manifest <- list(
  title = "Championship Success: data provenance manifest",
  description = "Every data-gathering, harmonization, linking, validation and hand-check step behind a regression-discontinuity study of athletes who narrowly reach (or miss) a final at the World Athletics Championships or Olympic Games, 1983-2025. Prepared for independent audit; self-contained.",
  generated = format(Sys.time(), "%Y-%m-%d %H:%M %Z"),
  study_design_summary = "Athletes in the first heat of a round cannot know the time needed to advance as a fastest non-automatic qualifier. Compare first-heat athletes who narrowly obtained vs. narrowly missed the last time-qualifying places. Running variable: percent margin relative to a leave-one-out cutoff. Outcomes over the four following seasons.",
  scraping_policy = "Public pages only; one request at a time with pauses (0.8-16 s by site) and a descriptive user agent; back off on throttling; never spoof headers, use private API keys, or work around blocks; cache everything and request only what is not cached.",
  steps = spec$steps, counts = counts, records = records, record_notes = record_notes)
write_json(manifest, file.path(out_dir, "data_provenance_manifest.json"), auto_unbox = TRUE, pretty = TRUE, na = "null", null = "null")
file.copy("../docs/audit/AUDIT_BRIEF.md", file.path(out_dir, "AUDIT_BRIEF.md"), overwrite = TRUE)
cat("audit package written to", normalizePath(out_dir), "\n")
cat("steps:", length(spec$steps), "| records:", paste(names(records), vapply(records, nrow, 0L), sep = "=", collapse = ", "), "\n")
