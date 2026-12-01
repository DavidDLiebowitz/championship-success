# Main regression-discontinuity analyses
suppressPackageStartupMessages({library(data.table); library(rdrobust); library(rddensity); library(rdlocrand)
  library(ggplot2); library(sandwich); library(lmtest); library(RDHonest)})
set.seed(20261125)
rd_all <- fread("../data/clean/rd_analysis.csv", colClasses = list(character = "aa_id"))
# All analyses use rounds whose documented advancement rule includes time-qualifier places (doc_ok == 1).
# Rounds without a consistent documentary rule (doc_ok == 0; rule inferred from WA results) enter only one
# sensitivity check below. Treatment is defined on the day (an athlete who appeared in the next round was treated), and
# the original marks of athletes later disqualified for doping are restored (15_recover_dq_marks.R), so they set
# cutoffs and places; those whose own result was annulled are not observations (see first_obs below). A sensitivity
# check drops rounds with a mark that could not be recovered (dq_unrec).
rd <- rd_all[doc_ok == 1]
# Raw performance: percent change from the pre-championship PB to the best time in t+1 to t+4 (positive = faster).
# It is observed only for athletes who record a time in the event after the championship; post_obs_h records that.
rd[has_profile == 1 & !is.na(pre_pb), post_obs_h := as.integer(!is.na(best_post_h))]
dir.create("../output/tables", showWarnings = FALSE, recursive = TRUE); dir.create("../output/figures", showWarnings = FALSE)
res <- list()
avail <- function(v, dat = rd, min_n = 300) v %in% names(dat) && sum(!is.na(dat[[v]])) >= min_n

fit <- function(dat, y, x = "x_pct", label = "", p = 1, h = NULL, kernel = "triangular", fuzzy = FALSE,
                covs = NULL, bwselect = "mserd", donut = 0, cluster = FALSE, cluster_var = NULL, b = NULL){
  if (!avail(y, dat, 50)) return(NULL)
  d <- dat[!is.na(get(y)) & !is.na(get(x)) & abs(get(x)) >= donut]
  if (!is.null(covs)) { covs <- covs[sapply(covs, function(v) avail(v, d, 50))]; d <- d[complete.cases(d[, ..covs])] }
  args <- list(y = d[[y]], x = d[[x]], c = 0, p = p, kernel = kernel, vce = "hc1",
               bwselect = bwselect, masspoints = "adjust")
  if (!is.null(h)) { args$h <- h; args$bwselect <- NULL }
  if (!is.null(b)) args$b <- b
  # One observation per athlete, so heteroskedasticity-robust SEs; cluster by athlete only when appearances are pooled
  if (cluster) args$cluster <- d$aa_id
  if (!is.null(cluster_var)) args$cluster <- d[[cluster_var]]   # inference check: clustered by round or championship
  if (fuzzy) args$fuzzy <- d$D
  if (length(covs)) args$covs <- as.matrix(d[, ..covs])
  o <- tryCatch(do.call(rdrobust, args), error = function(e) NULL)
  if (is.null(o)) return(NULL)
  m <- mean(d[get(x) < 0 & get(x) > -o$bws[1, 1], get(y)])
  data.table(label = label, outcome = y, running = x, est = o$coef[1], se_conv = o$se[1], est_bc = o$coef[2],
             se_rob = o$se[3], ci_lo = o$ci[3, 1], ci_hi = o$ci[3, 2], p_rob = o$pv[3], h = o$bws[1, 1], b = o$bws[2, 1],
             n_left = o$N_h[1], n_right = o$N_h[2], N = nrow(d), mean_below = m, p = p, kernel = kernel,
             covs = paste(covs, collapse = "+"))
}
add <- function(...) { r <- fit(...); if (!is.null(r)) res[[length(res) + 1]] <<- r; r }

# Pre-determined covariates: every characteristic in the balance table (Table 2), plus age squared. So that adjusted and
# unadjusted estimates use the same athletes, a missing covariate is set to zero and flagged with a missing-value
# indicator (cv_* columns; the raw variables are kept for the balance tests).
COVS_RAW <- intersect(c("age", "age2", "career_years", "years_since_first_champ", "n_prev_champs", "female",
                        "n_prior_seasons", "pb_gap_pct", "pre_score"), names(rd))
COVS <- character(0)
for (v in COVS_RAW) { cv <- paste0("cv_", v); rd[, (cv) := get(v)]
  if (rd[, anyNA(get(v))]) { mi <- paste0(cv, "_miss"); rd[, (mi) := as.integer(is.na(get(v)))]; rd[is.na(get(cv)), (cv) := 0]; COVS <- c(COVS, cv, mi) }
  else COVS <- c(COVS, cv) }
# One observation per athlete: each athlete enters an estimation sample once, at their first appearance in it
# (earliest championship, then earliest race date, then earliest round). Later championships enter only as
# outcomes. The follow-up restriction is applied after this choice, so it never moves an athlete's observation.
# Athletes whose result at the championship was later annulled for doping (annul_window; 08_build_analysis.R) keep
# setting cutoffs and places but are not observations: WA deletes their annulled marks, which cover the outcome window,
# so their outcomes are missing rather than zero. The choice of first appearance is made before this exclusion, so an
# excluded athlete does not re-enter at a later championship. keep_annul = TRUE gives the sensitivity check.
first_obs <- function(d, keep_annul = FALSE) {
  x <- d[order(comp_date, as.IDate(date, format = "%d-%m-%Y"), round_ord, discipline)][, .SD[1], by = aa_id]
  if (keep_annul) x else x[annul_window == 0] }
main_all <- rd[pre_final == 1 & first_heat == 1]   # all athlete-rounds: first heat of the round before the final
main_all_incl <- main_all
main_all <- main_all[annul_window == 0]
main <- first_obs(main_all_incl)                   # primary: first such appearance per athlete
mainH <- main[followup_ok == 1]                    # four seasons of follow-up observed
cat("Primary sample:", nrow(main), "athletes (of", nrow(main_all), "athlete-rounds); 4-yr follow-up:", nrow(mainH),
    "; with profiles:", sum(mainH$has_profile), "\n")

## ---- First stage ------------------------------------------------------------------------------
add(main, "D", label = "First stage")

## ---- Outcomes ------------------------------------------------------------------------------------
Y <- c(persist_h = "Seasons internationally active (t+1 to t+4)",
       improve_h = "Improves pre-championship PB (t+1 to t+4)",
       active_t1 = "Internationally active in t+1", improve_t1 = "Improves PB in t+1",
       persist_h_any = "Seasons with any recorded result (t+1 to t+4)",
       pct_change_h = "Percent change in best time (post vs. pre; positive = faster)",
       post_obs_h = "Records a time in the event (t+1 to t+4)",
       score_change_h = "Change in best WA points (post minus pre)",
       glob_h = "Later global championships attended (t+1 to t+4)",
       glob_next = "Competes at the next global championship",
       glob_disc_h = "Later global championships in same event (t+1 to t+4)",
       final_later_h = "Reaches a later global final (t+1 to t+4)",
       improve_any = "Improves PB in any later season", glob_all = "All later global championships")
Y <- Y[sapply(names(Y), avail)]
ROB_Y <- intersect(c("persist_h", "glob_h", "improve_h", "final_later_h"), names(Y))
for (y in names(Y)) {
  dd <- mainH   # one outcome sample: championships with four seasons of follow-up (through 2022)
  add(dd, y, label = "Primary")
  add(dd, y, label = "Primary + covariates", covs = COVS)
}

## ---- Lee (2009) bounds for the percent change in best time ------------------------------------------
# The outcome is missing for athletes who record no time in the event after the championship. If crossing the cutoff
# changes that probability, the observed-sample estimate compares different kinds of athletes. Following Lee (2009),
# applied locally at the cutoff, we (i) estimate the share observed just
# above and just below the cutoff with triangular-weighted local linear fits at the outcome's bandwidth; (ii) on the
# side with the higher share, trim the observed outcomes by p = (q_high - q_low) / q_high, from the top or the bottom,
# using kernel-weighted quantiles within the bandwidth; and (iii) re-estimate on each trimmed sample at the same
# bandwidth. The reported interval runs from the lower robust CI limit of the lower bound to the upper robust CI
# limit of the upper bound (conservative, in the spirit of Imbens and Manski, 2004).
wq <- function(v, w, p) { o <- order(v); v <- v[o]; cw <- cumsum(w[o]) / sum(w); v[which(cw >= p)[1]] }
lee_rd <- function(dat, y = "pct_change_h", s = "post_obs_h", label = "Lee bounds") {
  d <- dat[!is.na(get(s))]
  h <- fit(d, y)$h
  side_rate <- function(right) { dd <- d[(x_pct >= 0) == right & abs(x_pct) < h]; w <- 1 - abs(dd$x_pct) / h
    unname(coef(lm(dd[[s]] ~ dd$x_pct, weights = w))[1]) }
  qL <- side_rate(FALSE); qR <- side_rate(TRUE)
  hi_side <- qR > qL; p_trim <- abs(qR - qL) / max(qR, qL)
  obs <- d[get(s) == 1]
  on <- obs[(x_pct >= 0) == hi_side & abs(x_pct) < h]; w <- 1 - abs(on$x_pct) / h
  cut_top <- wq(on[[y]], w, 1 - p_trim); cut_bot <- wq(on[[y]], w, p_trim)
  keep <- function(drop_top) obs[(x_pct >= 0) != hi_side | abs(x_pct) >= h |
                                   (if (drop_top) get(y) <= cut_top else get(y) >= cut_bot)]
  # lower bound: drop the best outcomes above the cutoff, or the worst below; upper bound: the reverse
  rl <- fit(keep(drop_top = hi_side), y, h = h); ru <- fit(keep(drop_top = !hi_side), y, h = h)
  data.table(label = label, outcome = y, h = h, q_below = qL, q_above = qR, p_trim = p_trim,
             trimmed_side = ifelse(hi_side, "above", "below"), lower = rl$est, upper = ru$est,
             ci_lo = rl$ci_lo, ci_hi = ru$ci_hi, n_obs = nrow(obs), n_sample = nrow(d))
}
lee <- rbindlist(list(lee_rd(mainH, label = "Primary"),
                      lee_rd(first_obs(rd[first_heat == 1 & pre_final == 0])[followup_ok == 1], label = "Secondary: advance to next round")))
fwrite(lee, "../output/tables/lee_bounds.csv")
print(lee)

## ---- Validation: density and covariate balance -----------------------------------------------
dens <- function(dat, lab) {
  x <- dat$x_pct; x <- x[abs(x) < 5]
  o <- tryCatch(rddensity(X = x, c = 0, massPoints = TRUE), error = function(e) NULL)
  if (is.null(o)) return(NULL)
  data.table(sample = lab, T_jk = o$test$t_jk, p_jk = o$test$p_jk, n_left = o$N$eff_left, n_right = o$N$eff_right)
}
dtab <- rbindlist(list(dens(main, "First heat, round before final"),
                       dens(first_obs(rd[first_heat == 1]), "First heat, all rounds"),
                       dens(first_obs(rd[first_heat == 0 & last_heat == 0 & pre_final == 1]), "Middle heats, round before final"),
                       dens(first_obs(rd[last_heat == 1 & n_heats > 1 & pre_final == 1]), "Last heat, round before final"),
                       dens(first_obs(rd[last_heat == 1 & n_heats > 1]), "Last heat, all rounds")))
fwrite(dtab, "../output/tables/density_tests.csv")
covs_bal <- c(age = "Age (years)", career_years = "Years since first recorded season",
              years_since_first_champ = "Years since first global championship",
              n_prev_champs = "Prior global championships", female = "Female",
              n_prior_seasons = "Prior seasons with a season best in the event",
              pb_gap_pct = "Pre-championship PB relative to cutoff (%)", pre_score = "Pre-championship best WA points")
covs_bal <- covs_bal[sapply(names(covs_bal), avail)]
# Balance is tested on the sample that produces the outcome estimates (championships through 2022, four seasons of
# follow-up); the all-championships version (1983-2025, the first-stage sample) is reported in the appendix.
for (v in names(covs_bal)) { b0 <- add(mainH, v, label = "Balance")
  if (!is.null(b0)) { add(mainH, v, h = b0$h / 2, label = "Balance: half bandwidth"); add(mainH, v, h = b0$h * 2, label = "Balance: twice bandwidth") }
  add(main, v, label = "Balance: all championships")
  add(mainH[prior_final == 0], v, label = "Balance: no prior global final") }

## ---- Sensitivity ----------------------------------------------------------------------------------
for (y in ROB_Y) {
  h0 <- fit(mainH, y)$h
  for (m in c(0.5, 0.75, 1.5, 2)) add(mainH, y, label = sprintf("Bandwidth x%.2f", m), h = h0 * m)
  add(mainH, y, label = "Local quadratic", p = 2)
  add(mainH, y, label = "Uniform kernel", kernel = "uniform")
  add(mainH, y, label = "Epanechnikov kernel", kernel = "epanechnikov")
  add(mainH, y, label = "CER-optimal bandwidth", bwselect = "cerrd")
  add(mainH, y, label = "Donut (drop |margin| < 0.05%)", donut = 0.05)
  add(mainH, y, label = "Running variable: robust SD units", x = "x_sd")
  add(mainH[event_group == "Sprints/hurdles"], y, label = "Running variable: seconds (sprints/hurdles)", x = "x_sec")
  add(mainH, y, label = "Covariates: all pre-determined characteristics", covs = COVS)
  add(main_all[followup_ok == 1], y, label = "All appearances per athlete (clustered by athlete)", cluster = TRUE)
  add(main_all[followup_ok == 1][, .SD[sample(.N, 1)], by = aa_id], y, label = "One random appearance per athlete")
  multi <- rd[, uniqueN(discipline), by = aa_id][V1 > 1, aa_id]
  add(mainH[!aa_id %in% multi], y, label = "Excluding multi-event athletes")
  # finals before 1983 are unobserved, so prior experience is undercounted for the earliest cohorts
  add(mainH[comp_year >= 1991], y, label = "Championships from 1991 on")
  if (rd_all[doc_ok == 0, .N] > 0) add(first_obs(rd_all[pre_final == 1 & first_heat == 1])[followup_ok == 1], y, label = "Including rounds with provisional (inferred) rules")
  add(first_obs(main_all_incl[dq_unrec == 0])[followup_ok == 1], y, label = "Excluding rounds with an unrecovered annulled mark")
  add(first_obs(rd[pre_final == 1])[followup_ok == 1], y, label = "All heats")
  add(first_obs(rd[pre_final == 1 & last_heat == 0])[followup_ok == 1], y, label = "All heats except the last")
  for (gname in c("Sprints/hurdles", "Middle distance", "Long distance")) add(mainH[event_group == gname], y, label = paste("Events:", gname))
  add(mainH[female == 1], y, label = "Women"); add(mainH[female == 0], y, label = "Men")
  add(mainH[comp_type == "WC"], y, label = "World Championships"); add(mainH[comp_type == "OG"], y, label = "Olympic Games")
  med_age <- median(mainH$age, na.rm = TRUE)
  add(mainH[age < med_age], y, label = sprintf("Younger than median age (%.1f)", med_age))
  add(mainH[age >= med_age], y, label = sprintf("Median age or older (%.1f)", med_age))
  add(mainH[n_prev_champs == 0], y, label = "First global championship")
  add(mainH[n_prev_champs > 0], y, label = "Prior global championship experience")
  if (avail("career_years", mainH)) for (cs in sort(unique(na.omit(mainH$career_stage)))) add(mainH[career_stage == cs], y, label = paste("Career stage:", cs))
}
for (y in c("persist_h_1050", "persist_h_1150", "persist_h_pts", "persist_h_rel", "persist_h_any", "disc_seasons_h", "glob_share_h"))
  add(mainH, y, label = "Alternative persistence definition")

## ---- Data-construction checks (recommended by the independent data audit; Appendix table tab:datacheck) ---------
# Labels start with "Data: " so that they stay out of Figure 3 and the full robustness table. Variants of the build
# (08_build_analysis.R <variant>) are read from data/clean/rd_analysis_<variant>.csv.
DC_Y <- intersect(c("persist_h", "pct_change_h"), names(Y))
load_variant <- function(v) { f <- sprintf("../data/clean/rd_analysis_%s.csv", v); if (!file.exists(f)) return(NULL)
  d <- fread(f, colClasses = list(character = "aa_id"))[doc_ok == 1]
  first_obs(d[pre_final == 1 & first_heat == 1])[followup_ok == 1] }
VAR <- list("Data: indoor marks scored on WA's short-track points" = load_variant("indoor_wa"),
            "Data: hand-timed marks dropped" = load_variant("ht_drop"),
            "Data: presumed appeal advancers treated as time qualifiers" = load_variant("appeal_timeq"),
            "Data: annulled non-advancers' original times not restored" = load_variant("nonadv_none"))
TIE_CELLS <- if (file.exists("../data/verification/hand_tiebreaks.csv"))
  fread("../data/verification/hand_tiebreaks.csv", colClasses = "character")[grepl("outcome", basis) | case == "B2",
    paste(comp_year, comp_type, sex, discipline, round, sep = "_")] else character()
secH_dc <- first_obs(rd[pre_final == 0 & first_heat == 1])[followup_ok == 1]
for (y in DC_Y) {
  add(first_obs(main_all_incl, keep_annul = TRUE)[followup_ok == 1], y, label = "Data: including athletes whose results in the window were later annulled")
  add(mainH[sanctioned == 0], y, label = "Data: excluding athletes ever sanctioned for doping (outcomes only)")
  for (l in names(VAR)) if (!is.null(VAR[[l]])) add(VAR[[l]], y, label = l)
  add(first_obs(main_all_incl[hand_cell == 0])[followup_ok == 1], y, label = "Data: excluding rounds with any hand resolution")
  add(first_obs(main_all_incl[rule_exact == 1])[followup_ok == 1], y, label = "Data: rounds whose documented rule matches the advancers exactly")
  add(mainH, y, label = "Data: excluding athletes within 0.01% of the cutoff", donut = 0.01)
  add(mainH[!(comp_type == "OG" & comp_year <= 1992)], y, label = "Data: excluding the 1984-92 Olympic Games")
  # The performance baseline: excluding the focal race (earlier rounds still count), or strictly before the championship
  if (y == "pct_change_h") {
    add(copy(mainH)[, pct_change_h := pct_change_h_ex], y, label = "Data: baseline excluding the focal race")
    add(copy(mainH)[, pct_change_h := pct_change_h_st], y, label = "Data: baseline strictly before the championship") }
  add(secH_dc, y, label = "Data: secondary sample")
  add(secH_dc[!cell %in% TIE_CELLS], y, label = "Data: secondary sample, excluding rounds with outcome-ordered ties")
}
dc_n <- data.table(item = c("annul_window", "sanctioned_bw_left", "sanctioned_bw_right", "donut_left", "donut_right", "old_og"),
                   n = c(sum(first_obs(main_all_incl, keep_annul = TRUE)[followup_ok == 1]$annul_window),
                         0L, 0L, mainH[abs(x_pct) < 0.01 & x_pct < 0, .N], mainH[abs(x_pct) < 0.01 & x_pct >= 0, .N],
                         mainH[comp_type == "OG" & comp_year <= 1992, .N]))
h_p <- fit(mainH, "persist_h")$h
dc_n[item == "sanctioned_bw_left", n := mainH[sanctioned == 1 & x_pct < 0 & x_pct > -h_p, .N]]
dc_n[item == "sanctioned_bw_right", n := mainH[sanctioned == 1 & x_pct >= 0 & x_pct < h_p, .N]]
fwrite(dc_n, "../output/tables/data_check_counts.csv")

## ---- Placebo cutoffs (within one side of the true cutoff) -------------------------------------
for (y in ROB_Y) for (cc in c(-1, -0.75, -0.5, 0.5, 0.75, 1)) {
  d <- copy(if (cc < 0) mainH[x_pct < 0] else mainH[x_pct > 0])[, x_plc := x_pct - cc]
  add(d, y, x = "x_plc", label = sprintf("Placebo cutoff at %+.2f%%", cc))
}

## ---- Estimator: local linear probability / count vs. logit / Poisson -----------------------------
glm_rd <- function(dat, y, fam, h, covs = NULL){
  d <- dat[abs(x_pct) <= h & !is.na(get(y))]
  if (!is.null(covs)) d <- d[complete.cases(d[, ..covs])]
  d[, w := 1 - abs(x_pct) / h]
  f <- as.formula(paste(y, "~ above * x_pct", if (length(covs)) paste("+", paste(covs, collapse = "+")) else ""))
  m <- if (fam == "LPM/OLS") lm(f, data = d, weights = w) else glm(f, data = d, weights = w,
         family = if (fam == "Logit") quasibinomial("logit") else quasipoisson("log"))
  V <- vcovHC(m, type = "HC1")   # one observation per athlete
  if (fam == "LPM/OLS") { me <- unname(coef(m)["above"]); se <- sqrt(V["above", "above"]) } else {
    # average marginal effect of crossing the cutoff at x = 0, averaging over covariates
    X1 <- model.matrix(m); X1[, "above"] <- 1; X1[, "above:x_pct"] <- 0; X1[, "x_pct"] <- 0
    X0 <- X1; X0[, "above"] <- 0
    inv <- m$family$linkinv; mu.eta <- m$family$mu.eta; b <- coef(m)
    # drop coefficients that are not estimable (e.g., a missing-value indicator constant within the bandwidth)
    ok <- !is.na(b); b <- b[ok]; X1 <- X1[, ok, drop = FALSE]; X0 <- X0[, ok, drop = FALSE]; V <- V[names(b), names(b)]
    e1 <- X1 %*% b; e0 <- X0 %*% b
    me <- mean(inv(e1) - inv(e0))
    grad <- colMeans(as.vector(mu.eta(e1)) * X1 - as.vector(mu.eta(e0)) * X0)
    se <- sqrt(as.numeric(t(grad) %*% V %*% grad)) }
  data.table(label = paste0("Estimator: ", fam, if (length(covs)) " + covariates" else ""), outcome = y, running = "x_pct",
             est = me, se_conv = se, est_bc = NA, se_rob = se, ci_lo = me - 1.96 * se, ci_hi = me + 1.96 * se,
             p_rob = 2 * pnorm(-abs(me / se)), h = h, b = NA, n_left = sum(d$above == 0), n_right = sum(d$above == 1),
             N = nrow(d), mean_below = mean(d[above == 0][[y]]), p = 1, kernel = "triangular", covs = paste(covs, collapse = "+"))
}
cov_glm <- COVS   # same covariate set as the rdrobust estimates
for (y in intersect(c("persist_h", "improve_h", "active_t1", "improve_t1", "glob_h", "glob_next", "final_later_h"), names(Y))) {
  dd <- mainH
  h0 <- fit(dd, y)$h
  binary <- all(na.omit(dd[[y]]) %in% 0:1)
  alt <- if (binary) "Logit" else "Poisson"
  for (cv in list(NULL, cov_glm)) {
    res[[length(res) + 1]] <- glm_rd(dd, y, "LPM/OLS", h0, cv)
    res[[length(res) + 1]] <- glm_rd(dd, y, alt, h0, cv)
  }
}

## ---- Local randomization inference --------------------------------------------------------------
lr <- list()
for (y in ROB_Y) for (w in c(0.1, 0.2, 0.3)) {
  d <- mainH[!is.na(get(y))]
  o <- tryCatch(rdrandinf(d[[y]], d$x_pct, cutoff = 0, wl = -w, wr = w, reps = 2000, quietly = TRUE), error = function(e) NULL)
  if (!is.null(o)) lr[[length(lr) + 1]] <- data.table(outcome = y, window = w, diff = o$obs.stat, p_perm = o$p.value,
                                                     n_left = o$sumstats[2, 1], n_right = o$sumstats[2, 2])
}
fwrite(rbindlist(lr), "../output/tables/local_randomization.csv")

## ---- Secondary: advancing to the next round (rounds before the semifinal / quarterfinal) -------------
sec <- first_obs(rd[pre_final == 0 & first_heat == 1])
secH <- sec[followup_ok == 1]
add(sec, "D", label = "Secondary: first stage")
for (y in names(Y)) {
  dd <- secH
  add(dd, y, label = "Secondary: advance to next round")
  add(dd, y, label = "Secondary: advance to next round + covariates", covs = COVS)
}
for (y in ROB_Y) for (r in sort(unique(secH$round))) add(secH[round == r], y, label = paste("Secondary: advance from round", r))
for (v in names(covs_bal)) add(sec, v, label = "Secondary balance")

## ---- Exploratory (not pre-specified): heterogeneity by era and round of qualification -------------------
# Suggestive evidence on mechanisms. The financial return to advancing was small in the early, nominally amateur
# era and in early rounds (a place in a quarterfinal or semifinal), and large in the professional era for reaching a
# final (World Championships prize money from 1997, paid to the top eight; national funding tied to finals). The
# focal contrast is (a) advancing from an early round at the 1983-1991 World Championships and the 1984 and 1988
# Olympic Games with (d) qualifying for a final from a semifinal from 2000 on. Cells (b) and (c)
# complete the era-by-round grid, so that era and round can be separated, if only roughly.
ERA_Y <- intersect(c("persist_h", "glob_h", "glob_share_h", "glob_next", "improve_h", "final_later_h"), names(rd))
era_cells <- list(
  "Era: 1983-1991, advance from an early round" = first_obs(rd[first_heat == 1 & pre_final == 0 & comp_year < 1992]),
  "Era: 1983-1991, qualify for the final" = first_obs(rd[first_heat == 1 & pre_final == 1 & comp_year < 1992]),
  "Era: 2000-2025, advance from an early round" = first_obs(rd[first_heat == 1 & pre_final == 0 & comp_year >= 2000]),
  "Era: 2000-2025, qualify for the final from a semifinal" = first_obs(rd[first_heat == 1 & pre_final == 1 & round == "SF" & comp_year >= 2000]))
era_res <- list()
for (l in names(era_cells)) {
  d0 <- era_cells[[l]]
  r <- add(d0, "D", label = paste(l, "(first stage)")); if (!is.null(r)) era_res[[length(era_res) + 1]] <- r
  for (y in ERA_Y) { r <- add(d0[followup_ok == 1], y, label = l)
    if (!is.null(r)) era_res[[length(era_res) + 1]] <- r }
}
era_res <- rbindlist(era_res, fill = TRUE)
# difference between the focal cells (d) - (a): bias-corrected estimates, robust SEs (independent samples)
dd_era <- merge(era_res[label == names(era_cells)[4]], era_res[label == names(era_cells)[1]], by = "outcome", suffixes = c("_late", "_early"))
dd_era[, `:=`(diff = est_late - est_early, diff_bc = est_bc_late - est_bc_early, se_diff = sqrt(se_rob_late^2 + se_rob_early^2))]
dd_era[, `:=`(diff_lo = diff_bc - 1.96 * se_diff, diff_hi = diff_bc + 1.96 * se_diff, p_diff = 2 * pnorm(-abs(diff_bc / se_diff)))]
fwrite(era_res, "../output/tables/het_era_round.csv")
fwrite(dd_era[, .(outcome, diff, diff_lo, diff_hi, p_diff)], "../output/tables/het_era_round_diff.csv")
print(era_res[, .(label, outcome, est = round(est, 3), lo = round(ci_lo, 3), hi = round(ci_hi, 3), n_left, n_right, N, mean_below = round(mean_below, 3))])
print(dd_era[, .(outcome, diff = round(diff, 3), lo = round(diff_lo, 3), hi = round(diff_hi, 3), p = round(p_diff, 3))])

## ---- Exploratory (not pre-specified): event type and championship, primary sample ----------------------------------
# Two further settings in which the material stakes of reaching the final plausibly differ. Finals from 100 m to 800 m
# almost always have eight starters, so every finalist places in the top eight that World Championships prize money and
# many national funding schemes reward; finals from 1500 m up have 12 or more. Olympic finals may carry more exposure
# than World Championships finals. Split samples with their own bandwidths; differences use bias-corrected estimates and
# robust SEs (independent samples). Kept out of res (and so out of Figure 3 and the full robustness table).
MAT_Y <- intersect(c("persist_h", "glob_h", "pct_change_h", "improve_h", "final_later_h"), names(Y))
LANES8 <- c("100m", "200", "400", "100H", "110H", "400H", "800")
mat_g <- list("Mat: 8-lane finals (100 m to 800 m)" = mainH[discipline %in% LANES8], "Mat: Distance finals (1500 m and up)" = mainH[!discipline %in% LANES8],
              "Mat: World Championships" = mainH[comp_type == "WC"], "Mat: Olympic Games" = mainH[comp_type == "OG"])
mat_res <- rbindlist(lapply(names(mat_g), function(l) rbindlist(c(list(fit(mat_g[[l]], "D", label = paste(l, "(first stage)"))),
                                                               lapply(MAT_Y, function(y) fit(mat_g[[l]], y, label = l))), fill = TRUE)), fill = TRUE)
mdiff <- function(ga, gb, nm) { m <- merge(mat_res[label == ga], mat_res[label == gb], by = "outcome", suffixes = c("_a", "_b"))
  m[, .(contrast = nm, outcome, diff = est_a - est_b, diff_bc = est_bc_a - est_bc_b, se_diff = sqrt(se_rob_a^2 + se_rob_b^2))] }   # as in hdiff below
mat_diff <- rbind(mdiff("Mat: 8-lane finals (100 m to 800 m)", "Mat: Distance finals (1500 m and up)", "8-lane minus distance finals"),
                  mdiff("Mat: Olympic Games", "Mat: World Championships", "Olympic Games minus World Championships"))[outcome != "D"]
mat_diff[, `:=`(diff_lo = diff_bc - 1.96 * se_diff, diff_hi = diff_bc + 1.96 * se_diff, p_diff = 2 * pnorm(-abs(diff_bc / se_diff)))]
fwrite(mat_res, "../output/tables/het_material.csv"); fwrite(mat_diff, "../output/tables/het_material_diff.csv")
print(mat_diff[, .(contrast, outcome, diff = round(diff, 3), lo = round(diff_lo, 3), hi = round(diff_hi, 3), p = round(p_diff, 3))])

## ---- Heterogeneity by sex and age (primary sample) ------------------------------------------------
# Two approaches. (1) Split samples, each with its own MSE-optimal bandwidth; differences between groups use
# bias-corrected estimates and robust SEs, which are independent because each athlete appears once. (2) A pooled
# local-linear interaction model at the primary bandwidth (triangular weights, HC1 SEs, conventional inference), so
# that groups are compared at a common bandwidth. Age groups are defined within sex (sex-specific median), so that
# the age contrast is not a sex contrast in disguise; fixed bands (under 23, 23-27, 28+) are also reported.
HET_Y <- intersect(c("persist_h", "improve_h", "pct_change_h", "glob_h", "final_later_h", "post_obs_h"), names(rd))
# Experience: whether the athlete had already reached a global final (any event) at an earlier championship, i.e.,
# whether qualifying here would be their first global final. Alternative: any earlier global championship appearance.
# Finals before 1983 are not observed, so prior experience is undercounted for athletes in the earliest championships.
mainH[, prior_champ := as.integer(n_prev_champs > 0)]
mainH[, age_med_sex := median(age, na.rm = TRUE), by = sex]
mainH[, older := as.integer(age >= age_med_sex)]
mainH[, age_band := fcase(age < 23, "under 23", age < 28, "23-27", age >= 28, "28 and older")]
het_groups <- list(
  sex = list("Het: Women" = quote(female == 1), "Het: Men" = quote(female == 0)),
  age = list("Het: Younger (below sex-specific median age)" = quote(older == 0),
             "Het: Older (at or above sex-specific median age)" = quote(older == 1)),
  age_band = list("Het: Age under 23" = quote(age_band == "under 23"), "Het: Age 23-27" = quote(age_band == "23-27"),
                  "Het: Age 28 and older" = quote(age_band == "28 and older")),
  exp = list("Het: First global final" = quote(prior_final == 0), "Het: Prior global final" = quote(prior_final == 1)),
  exp_champ = list("Het: First global championship" = quote(prior_champ == 0), "Het: Prior global championship" = quote(prior_champ == 1)),
  sex_age = list("Het: Younger women" = quote(female == 1 & older == 0), "Het: Older women" = quote(female == 1 & older == 1),
                 "Het: Younger men" = quote(female == 0 & older == 0), "Het: Older men" = quote(female == 0 & older == 1)))
het_res <- list()
for (dim in names(het_groups)) for (l in names(het_groups[[dim]])) {
  d0 <- mainH[eval(het_groups[[dim]][[l]])]
  r <- fit(d0, "D", label = paste(l, "(first stage)")); if (!is.null(r)) het_res[[length(het_res) + 1]] <- r[, dim := dim]
  for (y in HET_Y) { r <- add(d0, y, label = l); if (!is.null(r)) het_res[[length(het_res) + 1]] <- copy(r)[, dim := dim] }
}
het_res <- rbindlist(het_res, fill = TRUE)
hdiff <- function(ga, gb, nm) {
  m <- merge(het_res[label == ga], het_res[label == gb], by = "outcome", suffixes = c("_a", "_b"))
  m[, .(contrast = nm, outcome, diff = est_a - est_b, diff_bc = est_bc_a - est_bc_b, se_diff = sqrt(se_rob_a^2 + se_rob_b^2))]
}
het_diff <- rbind(hdiff("Het: Women", "Het: Men", "Women minus men"),
                  hdiff("Het: Older (at or above sex-specific median age)", "Het: Younger (below sex-specific median age)", "Older minus younger"),
                  hdiff("Het: Age 28 and older", "Het: Age under 23", "28 and older minus under 23"),
                  hdiff("Het: Older women", "Het: Younger women", "Older minus younger: women"),
                  hdiff("Het: Older men", "Het: Younger men", "Older minus younger: men"),
                  hdiff("Het: Prior global final", "Het: First global final", "Prior final minus first final"),
                  hdiff("Het: Prior global championship", "Het: First global championship", "Prior championship minus first championship"))
het_diff[, `:=`(diff_lo = diff_bc - 1.96 * se_diff, diff_hi = diff_bc + 1.96 * se_diff, p_diff = 2 * pnorm(-abs(diff_bc / se_diff)))]
# pooled interaction model at the primary bandwidth
inter <- function(y, g, nm) {
  h <- out_primary_h(y); if (is.na(h)) return(NULL)
  d <- mainH[!is.na(get(y)) & !is.na(get(g)) & abs(x_pct) < h]
  d[, `:=`(yy = get(y), gg = get(g), T = as.integer(x_pct >= 0), w = 1 - abs(x_pct) / h)]
  m <- lm(yy ~ T * x_pct * gg, data = d, weights = w)
  ct <- coeftest(m, vcov = vcovHC(m, type = "HC1"))
  data.table(contrast = nm, outcome = y, h = h, N = nrow(d), est_g0 = ct["T", 1], diff = ct["T:gg", 1],
             se = ct["T:gg", 2], lo = ct["T:gg", 1] - 1.96 * ct["T:gg", 2], hi = ct["T:gg", 1] + 1.96 * ct["T:gg", 2], p = ct["T:gg", 4])
}
out_primary_h <- function(y) { r <- rbindlist(res, fill = TRUE)[label == "Primary" & outcome == y, h]; if (length(r)) r[1] else { f <- fit(mainH, y); if (is.null(f)) NA_real_ else f$h } }
mainH[, age_c := age - age_med_sex]
het_int <- rbindlist(lapply(HET_Y, function(y) rbindlist(list(
  inter(y, "female", "Women minus men (interaction)"),
  inter(y, "older", "Older minus younger (interaction)"),
  inter(y, "age_c", "Per year of age, centered at sex-specific median (interaction)"),
  inter(y, "prior_final", "Prior final minus first final (interaction)")))))
# Lee bounds for the percent change in best time, by subgroup (attrition may differ by age)
lee_g <- rbindlist(list(lee_rd(mainH[female == 1], label = "Het: Women"), lee_rd(mainH[female == 0], label = "Het: Men"),
  lee_rd(mainH[older == 0], label = "Het: Younger (below sex-specific median age)"), lee_rd(mainH[older == 1], label = "Het: Older (at or above sex-specific median age)"),
  lee_rd(mainH[prior_final == 0], label = "Het: First global final"), lee_rd(mainH[prior_final == 1], label = "Het: Prior global final")))
lee <- rbind(lee, lee_g); fwrite(lee, "../output/tables/lee_bounds.csv"); print(lee_g)
fwrite(het_res, "../output/tables/het_sex_age.csv")
fwrite(het_diff, "../output/tables/het_sex_age_diff.csv")
fwrite(het_int, "../output/tables/het_sex_age_interaction.csv")
print(het_res[, .(label, outcome, est = round(est, 3), lo = round(ci_lo, 3), hi = round(ci_hi, 3), n_left, n_right, N, mean_below = round(mean_below, 3))])
print(het_diff[, .(contrast, outcome, diff = round(diff, 3), lo = round(diff_lo, 3), hi = round(diff_hi, 3), p = round(p_diff, 3))])
print(het_int[, .(contrast, outcome, diff = round(diff, 3), lo = round(lo, 3), hi = round(hi, 3), p = round(p, 3), N)])

## ---- Inference, baselines, joint balance, and multiple testing (added after review) -------------------
# Written to separate files (except the random-appearance balance), so that they stay out of Figure 3 and the full
# robustness table. Everything that draws random numbers comes last, so the estimates above do not depend on it.
mainH[, champ := paste(comp_year, comp_type)]
INF_Y <- intersect(c("persist_h", "active_t1", "persist_h_any", "glob_h", "glob_next", "glob_disc_h", "pct_change_h", "post_obs_h",
                     "score_change_h", "improve_h", "improve_t1", "final_later_h"), names(Y))
prim <- rbindlist(res, fill = TRUE)[label == "Primary"]
# (a) Alternative inference. Clustered standard errors at the primary bandwidths (so that only the variance changes);
# honest confidence intervals (Armstrong and Kolesar, 2020; Kolesar and Rothe, 2018), which remain valid with a discrete
# running variable given a bound M on the curvature of the conditional mean: M from the rule of thumb, and twice it.
# RDHonest treats x > 0 as above the cutoff; exact ties (x = 0) are above it here, as in rdrobust.
inf <- list()
for (y in INF_Y) { p0 <- prim[outcome == y][1]
  inf[[length(inf) + 1]] <- copy(p0)[, label := "Robust bias-corrected (primary)"]
  for (cv in c("cell", "champ")) { r <- fit(mainH, y, h = p0$h, b = p0$b, cluster_var = cv,
      label = if (cv == "cell") "Clustered by round" else "Clustered by championship")
    if (!is.null(r)) inf[[length(inf) + 1]] <- r }
  d <- mainH[!is.na(get(y)) & !is.na(x_pct)][, xh := x_pct + 1e-8]
  f0 <- NULL
  for (mm in c(1, 2)) {
    o <- tryCatch(if (mm == 1) RDHonest(as.formula(paste(y, "~ xh")), data = d, cutoff = 0, kern = "triangular", opt.criterion = "MSE")
                  else RDHonest(as.formula(paste(y, "~ xh")), data = d, cutoff = 0, kern = "triangular", opt.criterion = "MSE", M = 2 * f0$coefficients$M),
                  error = function(e) { message("RDHonest failed for ", y, ": ", conditionMessage(e)); NULL })
    if (is.null(o)) break
    if (mm == 1) f0 <- o
    cf <- o$coefficients
    inf[[length(inf) + 1]] <- data.table(label = if (mm == 1) "Honest (rule-of-thumb M)" else "Honest (twice the rule-of-thumb M)", outcome = y,
      est = cf$estimate, se_rob = cf$std.error, ci_lo = cf$conf.low, ci_hi = cf$conf.high, p_rob = cf$p.value, h = cf$bandwidth,
      M = cf$M, max_bias = cf$maximum.bias, N = nrow(d)) } }
inf <- rbindlist(inf, fill = TRUE)
fwrite(inf, "../output/tables/inference.csv")
print(inf[outcome %in% c("persist_h", "pct_change_h", "glob_h", "improve_h", "final_later_h"), .(label, outcome, est = round(est, 3), lo = round(ci_lo, 3), hi = round(ci_hi, 3), h = round(h, 3))])

# (b) The performance baseline: excluding the focal race, or strictly before the championship; and whether the focal
# race itself set the pre-championship best (a mechanical link between the running variable and the baseline).
bchk <- rbindlist(list(
  fit(mainH, "pct_change_h_ex", label = "Percent change: baseline excluding the focal race"),
  fit(mainH, "pct_change_h_st", label = "Percent change: baseline strictly before the championship"),
  fit(mainH, "improve_h_ex", label = "Improves PB: baseline excluding the focal race"),
  fit(mainH, "improve_h_st", label = "Improves PB: baseline strictly before the championship"),
  fit(mainH, "focal_sets_pb", label = "Focal race set the pre-championship best")), fill = TRUE)
fwrite(bchk, "../output/tables/baseline_checks.csv"); print(bchk[, .(label, est = round(est, 3), lo = round(ci_lo, 3), hi = round(ci_hi, 3), N)])

# (c) Joint balance. (i) Stacked local linear regressions of each standardized characteristic at a common bandwidth (the
# primary persistence bandwidth), with a Wald test that all discontinuities are zero; standard errors clustered by
# athlete across equations; conventional inference. (ii) Discontinuities in each outcome as predicted by the
# characteristics (OLS of the outcome on the covariate set of the adjusted estimates, in the full analytic sample).
joint_bal <- function(dat, h, vars, lab) {
  st <- rbindlist(lapply(vars, function(v) { d <- dat[!is.na(get(v)) & abs(x_pct) < h]
    data.table(aa_id = d$aa_id, eq = v, val = (d[[v]] - mean(d[[v]])) / sd(d[[v]]), T = as.integer(d$x_pct >= 0), x = d$x_pct, w = 1 - abs(d$x_pct) / h) }))
  m <- lm(val ~ 0 + eq + eq:T + eq:x + eq:T:x, data = st, weights = w)
  V <- vcovCL(m, cluster = st$aa_id, type = "HC1")
  k <- grep("^eq[^:]+:T$", names(coef(m)), value = TRUE); b <- coef(m)[k]
  W <- as.numeric(t(b) %*% solve(V[k, k]) %*% b)
  data.table(sample = lab, h = h, chi2 = W, df = length(k), p = pchisq(W, length(k), lower.tail = FALSE), N = uniqueN(st$aa_id)) }
h_p <- prim[outcome == "persist_h", h][1]
jb <- rbindlist(list(joint_bal(mainH, h_p, names(covs_bal), "Analytic sample (1983-2022)"),
                     joint_bal(main, h_p, names(covs_bal), "All championships (1983-2025)"),
                     joint_bal(mainH[prior_final == 0], h_p, names(covs_bal), "No prior global final")))
pb <- list()
for (y in c("persist_h", "glob_h", "pct_change_h", "improve_h", "final_later_h")) {
  d <- copy(mainH[!is.na(get(y))]); m <- lm(as.formula(paste(y, "~", paste(COVS, collapse = "+"))), data = d)
  d[, yhat := predict(m, newdata = d)]
  r <- fit(d, "yhat", label = "Balance: outcome predicted by characteristics"); if (!is.null(r)) pb[[length(pb) + 1]] <- r[, outcome := y][, r2 := summary(m)$r.squared] }
pb <- rbindlist(pb)
fwrite(jb, "../output/tables/balance_joint.csv"); fwrite(pb, "../output/tables/balance_predicted.csv"); print(jb); print(pb[, .(outcome, est = round(est, 3), lo = round(ci_lo, 3), hi = round(ci_hi, 3), r2 = round(r2, 3))])

# (d) Balance with one randomly chosen appearance per athlete (random draw; after every other estimate)
rand1 <- main_all[followup_ok == 1][, .SD[sample(.N, 1)], by = aa_id]
for (v in names(covs_bal)) add(rand1, v, label = "Balance: one random appearance per athlete")
jb <- rbind(jb, joint_bal(rand1, h_p, names(covs_bal), "One random appearance per athlete")); fwrite(jb, "../output/tables/balance_joint.csv")

# (e) Romano-Wolf step-down adjusted p-values (Romano and Wolf, 2005) for the 15 subgroup differences reported for the
# five main outcomes (women vs. men, older vs. younger, prior vs. first final). Bootstrap: resample athletes from the
# analytic sample, re-estimate each subgroup at its original bandwidths, and studentize each difference.
set.seed(20261128)
RW_C <- list(c("Het: Women", "Het: Men", "Women minus men"),
             c("Het: Older (at or above sex-specific median age)", "Het: Younger (below sex-specific median age)", "Older minus younger"),
             c("Het: Prior global final", "Het: First global final", "Prior final minus first final"))
RW_G <- c(het_groups$sex, het_groups$age, het_groups$exp)
RW_Y <- intersect(c("persist_h", "glob_h", "pct_change_h", "improve_h", "final_later_h"), HET_Y)
hb <- het_res[label %in% names(RW_G) & outcome %in% RW_Y, .(label, outcome, h, b)]
obs <- rbindlist(lapply(RW_C, function(cc) het_diff[contrast == cc[3] & outcome %in% RW_Y, .(contrast, outcome, diff_bc, se_diff, ga = cc[1], gb = cc[2])]))
obs[, t := diff_bc / se_diff]
B_RW <- as.integer(Sys.getenv("B_RW", "999"))
tstar <- matrix(NA_real_, B_RW, nrow(obs))
for (bb in seq_len(B_RW)) {
  db <- mainH[sample(.N, .N, replace = TRUE)]
  eb <- rbindlist(lapply(seq_len(nrow(hb)), function(i) { g <- hb$label[i]; y <- hb$outcome[i]
    r <- fit(db[eval(RW_G[[g]])], y, h = hb$h[i], b = hb$b[i]); if (is.null(r)) NULL else data.table(label = g, outcome = y, est_bc = r$est_bc, se = r$se_rob) }))
  for (k in seq_len(nrow(obs))) { a <- eb[label == obs$ga[k] & outcome == obs$outcome[k]]; z <- eb[label == obs$gb[k] & outcome == obs$outcome[k]]
    if (nrow(a) && nrow(z)) tstar[bb, k] <- ((a$est_bc - z$est_bc) - obs$diff_bc[k]) / sqrt(a$se^2 + z$se^2) } }
ok <- complete.cases(tstar); tstar <- abs(tstar[ok, , drop = FALSE])
o <- order(-abs(obs$t)); p_rw <- numeric(nrow(obs))
for (j in seq_along(o)) { rest <- o[j:length(o)]
  p_rw[o[j]] <- mean(apply(tstar[, rest, drop = FALSE], 1, max) >= abs(obs$t[o[j]])) }
for (j in seq_along(o)[-1]) p_rw[o[j]] <- max(p_rw[o[j]], p_rw[o[j - 1]])
obs[, `:=`(p_unadj = 2 * pnorm(-abs(t)), p_rw = p_rw, B = sum(ok))]
fwrite(obs, "../output/tables/het_romano_wolf.csv"); print(obs[, .(contrast, outcome, diff_bc = round(diff_bc, 3), p_unadj = round(p_unadj, 3), p_rw = round(p_rw, 3))])

out <- rbindlist(res, fill = TRUE)
fwrite(out, "../output/tables/rd_estimates.csv")
print(out[label %in% c("First stage", "Primary", "Primary + covariates", "Balance", "Secondary: advance to next round"),
          .(label, outcome, est = round(est, 3), se = round(se_rob, 3), p = round(p_rob, 3), h = round(h, 2), n_left, n_right, mean_below = round(mean_below, 3))])
print(dtab)

## ---- Figures ----------------------------------------------------------------------------------------
theme_set(theme_bw(base_size = 11) + theme(panel.grid.minor = element_blank()))
binplot <- function(dat, y, ylab, file, xlim = 1.5, nb = 12) {
  if (!avail(y, dat, 50)) return(invisible(NULL))
  d <- dat[!is.na(get(y)) & abs(x_pct) <= xlim]
  br <- unique(c(seq(-xlim, 0, length.out = nb + 1), seq(0, xlim, length.out = nb + 1)))
  d[, bin := cut(x_pct, breaks = br, include.lowest = TRUE, right = FALSE)]
  b <- d[, .(x = mean(x_pct), y = mean(get(y)), n = .N), by = bin]
  g <- ggplot() + geom_point(data = b, aes(x, y, size = n), shape = 21, fill = "grey55", colour = "grey15", alpha = .85) +
    geom_smooth(data = d[x_pct < 0], aes(x_pct, get(y)), method = "lm", formula = y ~ x, colour = "black", fill = "grey80", linewidth = .6) +
    geom_smooth(data = d[x_pct >= 0], aes(x_pct, get(y)), method = "lm", formula = y ~ x, colour = "black", fill = "grey80", linewidth = .6) +
    geom_vline(xintercept = 0, linetype = "dashed") + scale_size_area(max_size = 4, guide = "none") +
    labs(x = "Margin relative to leave-one-out qualifying time (% faster)", y = ylab)
  ggsave(file, g, width = 6, height = 3.8)
}
binplot(main, "D", "Advanced to the final", "../output/figures/fs_primary.pdf")
for (y in names(Y)) binplot(mainH, y, Y[[y]], sprintf("../output/figures/rd_%s.pdf", y))
for (v in names(covs_bal)) binplot(main, v, covs_bal[[v]], sprintf("../output/figures/bal_%s.pdf", v))
dd <- rbind(main, first_obs(rd[pre_final == 1 & last_heat == 1 & n_heats > 1]))[abs(x_pct) <= 2]
dd[, grp := factor(ifelse(first_heat == 1, "First heat (cutoff unknown)", "Last heat (cutoff known)"),
                   levels = c("First heat (cutoff unknown)", "Last heat (cutoff known)"))]
g <- ggplot(dd, aes(x_pct)) + geom_histogram(breaks = seq(-2, 2, by = 0.1), fill = "grey55", colour = "white") +
  geom_vline(xintercept = 0, linetype = "dashed") + facet_wrap(~grp, ncol = 1, scales = "free_y") +
  labs(x = "Margin relative to leave-one-out qualifying time (% faster)", y = "Athletes")
ggsave("../output/figures/density_first_last.pdf", g, width = 6, height = 5)
cp <- out[outcome %in% ROB_Y & !grepl("^Secondary|^Era|^Het|^Data: |fuzzy|Placebo|Balance|First stage|Alternative", label) & !grepl("^Primary \\+", label)]
cp[, outcome_lab := factor(Y[outcome], levels = Y[ROB_Y])]
cp[, label := factor(label, levels = rev(unique(label)))]
g <- ggplot(cp, aes(est, label)) + geom_vline(xintercept = 0, colour = "grey50") +
  geom_errorbarh(aes(xmin = ci_lo, xmax = ci_hi), height = 0, colour = "grey30") + geom_point(size = 1.4) +
  facet_wrap(~outcome_lab, scales = "free_x", nrow = 1) + labs(x = "RD estimate with 95% confidence interval", y = NULL) +
  theme_bw(base_size = 8)
ggsave("../output/figures/coefplot_robustness.pdf", g, width = 10, height = 8)
pl <- out[grepl("Placebo", label) & outcome %in% ROB_Y]
pl[, cc := as.numeric(sub("Placebo cutoff at ([+-][0-9.]+)%", "\\1", label))]
pl <- rbind(pl, out[label == "Primary" & outcome %in% ROB_Y][, cc := 0], fill = TRUE)
pl[, outcome_lab := factor(Y[outcome], levels = Y[ROB_Y])]
g <- ggplot(pl, aes(cc, est)) + geom_hline(yintercept = 0, colour = "grey50") +
  geom_pointrange(aes(ymin = ci_lo, ymax = ci_hi, shape = cc == 0), size = .3) + scale_shape_manual(values = c(1, 16), guide = "none") +
  facet_wrap(~outcome_lab, scales = "free_y", nrow = 1, labeller = label_wrap_gen(width = 28)) + labs(x = "Cutoff location (% margin; 0 = actual cutoff)", y = "RD estimate")
ggsave("../output/figures/placebo_cutoffs.pdf", g, width = 10, height = 3.2)
writeLines(capture.output(sessionInfo()), "../output/sessionInfo.txt")
