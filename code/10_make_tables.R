# Produce LaTeX tables and a file of numeric macros (paper/numbers.tex) from the analysis output
suppressPackageStartupMessages({library(data.table)})
rd_all <- fread("../data/clean/rd_analysis.csv", colClasses = list(character = "aa_id"))
rd  <- rd_all[doc_ok == 1]   # rounds with a documented rule that includes time-qualifying places (as in 09)
rd[has_profile == 1 & !is.na(pre_pb), post_obs_h := as.integer(!is.na(best_post_h))]   # as in 09
est <- fread("../output/tables/rd_estimates.csv")
dens <- fread("../output/tables/density_tests.csv")
lr <- if (file.exists("../output/tables/local_randomization.csv")) fread("../output/tables/local_randomization.csv") else data.table()
TD <- "../paper/tables"; dir.create(TD, showWarnings = FALSE)
f3 <- function(x) ifelse(is.na(x), "", formatC(x, format = "f", digits = 3))
f2 <- function(x) ifelse(is.na(x), "", formatC(x, format = "f", digits = 2))
stars <- function(p) ifelse(is.na(p), "", ifelse(p < .01, "$^{***}$", ifelse(p < .05, "$^{**}$", ifelse(p < .1, "$^{*}$", ""))))
ci <- function(lo, hi) sprintf("[%s, %s]", f3(lo), f3(hi))
numword <- function(n, cap = FALSE) { w <- c("none", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten")
  s <- if (n <= 10) w[n + 1] else as.character(n); if (cap) paste0(toupper(substr(s, 1, 1)), substr(s, 2, nchar(s))) else s }
lab <- c(persist_h = "Seasons internationally active, $t{+}1$ to $t{+}4$ (0--4)",
         improve_h = "Improves pre-championship PB, $t{+}1$ to $t{+}4$",
         active_t1 = "Internationally active in $t{+}1$", improve_t1 = "Improves pre-championship PB in $t{+}1$",
         persist_h_any = "Seasons with any recorded result, $t{+}1$ to $t{+}4$",
         pct_change_h = "Percent change in best time, $t{+}1$ to $t{+}4$ (positive = faster)",
         post_obs_h = "Records a time in the event, $t{+}1$ to $t{+}4$",
         score_change_h = "Change in best WA points, post minus pre",
         glob_h = "Later global championships, $t{+}1$ to $t{+}4$",
         glob_next = "Competes at the next global championship",
         glob_disc_h = "Later global championships in same event, $t{+}1$ to $t{+}4$",
         final_later_h = "Reaches a later global final, $t{+}1$ to $t{+}4$",
         improve_any = "Improves pre-championship PB in any later season",
         glob_all = "All later global championships",
         D = "Advanced to the next round",
         age = "Age (years)", career_years = "Years since first recorded season",
         years_since_first_champ = "Years since first global championship",
         n_prev_champs = "Prior global championships", female = "Female",
         n_prior_seasons = "Prior seasons with a season best in the event",
         pb_gap_pct = "Pre-championship PB relative to cutoff (\\%)", pre_score = "Pre-championship best WA points",
         persist_h_1050 = "Seasons active: $\\geq$1050 points or top 500", persist_h_1150 = "Seasons active: $\\geq$1150 points or top 100",
         persist_h_pts = "Seasons active: $\\geq$1100 points only", persist_h_rel = "Seasons within 3\\% of pre-championship PB",
         disc_seasons_h = "Seasons with a season best in the event", glob_share_h = "Share of available global championships attended")
ord <- intersect(names(lab), unique(est$outcome))

row_est <- function(o, l) { r <- est[outcome == o & label == l][1]; if (is.na(r$est)) return(c("", "")); c(paste0(f3(r$est), stars(r$p_rob)), ci(r$ci_lo, r$ci_hi)) }
write_tab <- function(file, lines) writeLines(lines, file.path(TD, file))
# Row label in a zero-height box of the label column's width: a wrapped label runs down beside the CI row(s) instead of
# stretching the estimate row (which would leave a gap between an estimate and its CI).
slab <- function(x, w) sprintf("\\smash{\\parbox[t]{%s}{\\raggedright %s}}", w, x)

## ---- Table: main estimates ----------------------------------------------------------------------
# Persistence first (an athlete must persist to perform), then performance, led by the percent change in best time
main_out <- intersect(c("persist_h", "active_t1", "persist_h_any", "glob_h", "glob_next", "glob_disc_h",
                        "pct_change_h", "post_obs_h", "score_change_h", "improve_h", "improve_t1", "final_later_h"), unique(est[label == "Primary", outcome]))
L <- c("\\begin{tabular}{L{5.2cm}*{2}{c}ccc}", "\\toprule",
       " & (1) & (2) & & & \\\\",
       "Outcome & RD estimate & + Covariates & Mean below & $h$ & $N_{-}/N_{+}$ \\\\", "\\midrule")
for (o in main_out) {
  if (o == main_out[1]) L <- c(L, "\\multicolumn{6}{l}{\\textit{Persistence}} \\\\")
  if (o == "pct_change_h") L <- c(L, "\\midrule", "\\multicolumn{6}{l}{\\textit{Performance}} \\\\")
  a <- est[outcome == o & label == "Primary"][1]; b <- row_est(o, "Primary + covariates")
  L <- c(L, sprintf("%s & %s & %s & %s & %s & %d/%d \\\\", slab(lab[o], "5.2cm"), paste0(f3(a$est), stars(a$p_rob)), b[1],
                    f3(a$mean_below), f2(a$h), a$n_left, a$n_right),
         sprintf(" & %s & %s & & & \\\\[4pt]", ci(a$ci_lo, a$ci_hi), b[2]))
}
fs <- est[outcome == "D" & label == "First stage"][1]
L <- c(L, "\\midrule", sprintf("First stage: advanced to final & %s & & %s & %s & %d/%d \\\\", paste0(f3(fs$est), stars(fs$p_rob)), f3(fs$mean_below), f2(fs$h), fs$n_left, fs$n_right),
       sprintf(" & %s & & & & \\\\", ci(fs$ci_lo, fs$ci_hi)), "\\bottomrule", "\\end{tabular}")
write_tab("tab_main.tex", L)

## ---- Table: balance and density ---------------------------------------------------------------
bal <- intersect(c("age", "career_years", "years_since_first_champ", "n_prev_champs", "female", "n_prior_seasons", "pb_gap_pct", "pre_score"),
                 unique(est[label == "Balance", outcome]))
L <- c("\\begin{tabular}{L{4.6cm}ccccc}", "\\toprule", "Pre-determined characteristic & RD estimate & 95\\% CI & Mean below & $h$ & $N_{-}/N_{+}$ \\\\", "\\midrule",
       "\\multicolumn{6}{l}{\\textit{A. Covariate balance (primary sample, championships through 2022)}} \\\\")
for (o in bal) { a <- est[outcome == o & label == "Balance"][1]
  L <- c(L, sprintf("%s & %s & %s & %s & %s & %d/%d \\\\", lab[o], paste0(f3(a$est), stars(a$p_rob)), ci(a$ci_lo, a$ci_hi), f3(a$mean_below), f2(a$h), a$n_left, a$n_right)) }
jb <- fread("../output/tables/balance_joint.csv"); pbal <- fread("../output/tables/balance_predicted.csv")
j0 <- jb[grepl("^Analytic", sample)]
L <- c(L, sprintf("Joint test, all %d characteristics & \\multicolumn{2}{l}{$\\chi^2(%d) = %s$, $p = %s$} & & %s & \\\\", j0$df, j0$df, f2(j0$chi2), f3(j0$p), f2(j0$h)),
       "\\midrule", "\\multicolumn{6}{l}{\\textit{B. Outcomes predicted by the characteristics}} \\\\")
lab_pb <- c(persist_h = "Seasons internationally active (0--4)", glob_h = "Later global championships", pct_change_h = "\\% change in best time (+ = faster)",
            improve_h = "Improves pre-championship PB", final_later_h = "Reaches a later global final")
for (o in intersect(names(lab_pb), pbal$outcome)) { a <- pbal[outcome == o][1]
  L <- c(L, sprintf("%s & %s & %s & %s & %s & %d/%d \\\\", lab_pb[o], paste0(f3(a$est), stars(a$p_rob)), ci(a$ci_lo, a$ci_hi), f3(a$mean_below), f2(a$h), a$n_left, a$n_right)) }
L <- c(L, "\\midrule", "\\multicolumn{6}{l}{\\textit{C. Density test (Cattaneo, Jansson, and Ma, 2020)}} \\\\",
       "Sample & $T$ & $p$-value & & & $N_{-}/N_{+}$ \\\\")
for (i in seq_len(nrow(dens))) L <- c(L, sprintf("%s & %s & %s & & & %d/%d \\\\", dens$sample[i], f2(dens$T_jk[i]), f3(dens$p_jk[i]), dens$n_left[i], dens$n_right[i]))
L <- c(L, "\\bottomrule", "\\end{tabular}")
write_tab("tab_balance.tex", L)

## ---- Table: estimator sensitivity -----------------------------------------------------------------
eo <- unique(est[grepl("^Estimator", label), outcome])
L <- c("\\begin{tabular}{L{4.6cm}cccc}", "\\toprule",
       " & \\multicolumn{2}{c}{Without covariates} & \\multicolumn{2}{c}{With covariates} \\\\ \\cmidrule(lr){2-3} \\cmidrule(lr){4-5}",
       "Outcome & Linear & Logit / Poisson & Linear & Logit / Poisson \\\\", "\\midrule")
for (o in intersect(names(lab), eo)) {
  g <- function(pat) { r <- est[outcome == o & grepl(pat, label)][1]; c(paste0(f3(r$est), stars(r$p_rob)), sprintf("(%s)", f3(r$se_rob))) }
  a <- g("^Estimator: LPM/OLS$"); b <- g("^Estimator: (Logit|Poisson)$"); c <- g("^Estimator: LPM/OLS \\+"); d <- g("^Estimator: (Logit|Poisson) \\+")
  L <- c(L, sprintf("%s & %s & %s & %s & %s \\\\", lab[o], a[1], b[1], c[1], d[1]), sprintf(" & %s & %s & %s & %s \\\\[2pt]", a[2], b[2], c[2], d[2]))
}
L <- c(L, "\\bottomrule", "\\end{tabular}")
write_tab("tab_estimators.tex", L)

## ---- Table: secondary analysis ---------------------------------------------------------------------
so <- intersect(main_out, unique(est[label == "Secondary: advance to next round", outcome]))
L <- c("\\begin{tabular}{L{4.6cm}ccccc}", "\\toprule", "Outcome & RD estimate & + Covariates & Mean below & $h$ & $N_{-}/N_{+}$ \\\\", "\\midrule")
for (o in so) { a <- est[outcome == o & label == "Secondary: advance to next round"][1]; b <- row_est(o, "Secondary: advance to next round + covariates")
  L <- c(L, sprintf("%s & %s & %s & %s & %s & %d/%d \\\\", slab(lab[o], "4.6cm"), paste0(f3(a$est), stars(a$p_rob)), b[1], f3(a$mean_below), f2(a$h), a$n_left, a$n_right),
         sprintf(" & %s & %s & & & \\\\[4pt]", ci(a$ci_lo, a$ci_hi), b[2])) }
s1 <- est[outcome == "D" & label == "Secondary: first stage"][1]
L <- c(L, "\\midrule", sprintf("%s & %s & & %s & %s & %d/%d \\\\", slab("First stage: advanced to next round", "4.6cm"), paste0(f3(s1$est), stars(s1$p_rob)), f3(s1$mean_below), f2(s1$h), s1$n_left, s1$n_right),
       sprintf(" & %s & & & & \\\\", ci(s1$ci_lo, s1$ci_hi)), "\\bottomrule", "\\end{tabular}")
write_tab("tab_secondary.tex", L)

## ---- Appendix table: every robustness estimate ---------------------------------------------------
rob <- est[!label %in% c("Primary", "Primary, fuzzy", "Primary + covariates", "Balance", "First stage", "Secondary balance", "Secondary: first stage") & !grepl("^Era|^Het|^Data: ", label) & outcome %in% names(lab)]
L <- c("\\begin{longtable}{L{5.7cm}L{4.2cm}ccc}", "\\caption{All robustness and heterogeneity estimates}\\label{tab:robfull}\\\\", "\\toprule", "Specification & Outcome & Estimate & 95\\% CI & $N_{-}/N_{+}$ \\\\", "\\midrule", "\\endfirsthead",
       "\\multicolumn{5}{l}{\\textit{Table \\ref{tab:robfull}, continued}} \\\\", "\\toprule", "Specification & Outcome & Estimate & 95\\% CI & $N_{-}/N_{+}$ \\\\", "\\midrule", "\\endhead")
for (i in seq_len(nrow(rob))) { r <- rob[i]
  L <- c(L, sprintf("%s & %s & %s & %s & %d/%d \\\\", gsub("%", "\\\\%", gsub("&", "and", r$label)), lab[r$outcome], paste0(f3(r$est), stars(r$p_rob)), ci(r$ci_lo, r$ci_hi), r$n_left, r$n_right)) }
L <- c(L, "\\bottomrule", "\\end{longtable}")
write_tab("tab_robustness_full.tex", L)

if (nrow(lr)) {
  L <- c("\\begin{tabular}{L{4.6cm}cccc}", "\\toprule", "Outcome & Window ($\\pm$\\%) & Difference in means & Permutation $p$ & $N_{-}/N_{+}$ \\\\", "\\midrule")
  for (i in seq_len(nrow(lr))) L <- c(L, sprintf("%s & %s & %s & %s & %d/%d \\\\", lab[lr$outcome[i]], f2(lr$window[i]), f3(lr$diff[i]), f3(lr$p_perm[i]), as.integer(lr$n_left[i]), as.integer(lr$n_right[i])))
  L <- c(L, "\\bottomrule", "\\end{tabular}")
  write_tab("tab_locrand.tex", L)
}

## ---- Table: descriptive statistics ------------------------------------------------------------------
# One observation per athlete (first appearance in the sample), as in 09_rd_analysis.R
# athletes whose own result was later annulled are not observations (see 09_rd_analysis.R)
first_obs <- function(d, keep_annul = FALSE) { x <- d[order(comp_date, as.IDate(date, format = "%d-%m-%Y"), round_ord, discipline)][, .SD[1], by = aa_id]
  if (keep_annul) x else x[annul_window == 0] }
main_all <- rd[pre_final == 1 & first_heat == 1]
main <- first_obs(main_all)
main_all <- main_all[annul_window == 0]
dvars <- intersect(c("age", "career_years", "n_prev_champs", "female", "D", "persist_h", "improve_h", "glob_h", "glob_next", "final_later_h"), names(rd))
dsum <- function(d, v) { x <- d[[v]]; sprintf("%s & %s", f2(mean(x, na.rm = TRUE)), f2(sd(x, na.rm = TRUE))) }
# Near-cutoff columns use the MSE-optimal bandwidth of the primary persistence estimate, so that they describe the
# athletes who drive the headline estimate (treated: x_pct >= 0, as in rdrobust)
h_desc <- est[outcome == "persist_h" & label == "Primary"]$h[1]
near <- main[abs(x_pct) <= h_desc]
L <- c("\\begin{tabular}{L{4.6cm}*{6}{c}}", "\\toprule", " & \\multicolumn{2}{c}{All first-heat athletes} & \\multicolumn{2}{c}{Below cutoff} & \\multicolumn{2}{c}{Above cutoff} \\\\",
       "\\cmidrule(lr){2-3}\\cmidrule(lr){4-5}\\cmidrule(lr){6-7}", " & Mean & SD & Mean & SD & Mean & SD \\\\", "\\midrule")
# Characteristics and the first stage use every championship; outcomes use championships with four seasons of
# follow-up (through 2022), as in the estimates
ovars <- intersect(c("persist_h", "improve_h", "glob_h", "glob_next", "final_later_h"), dvars)
nrow_line <- function(lab_, a, b, c) sprintf("%s & \\multicolumn{2}{c}{%s} & \\multicolumn{2}{c}{%s} & \\multicolumn{2}{c}{%s} \\\\", lab_, format(a, big.mark = ","), format(b, big.mark = ","), format(c, big.mark = ","))
L <- c(L, "\\multicolumn{7}{l}{\\textit{Characteristics and first stage (championships 1983--2025)}} \\\\")
for (v in setdiff(dvars, ovars)) L <- c(L, sprintf("%s & %s & %s & %s \\\\", lab[v], dsum(main, v), dsum(near[x_pct < 0], v), dsum(near[x_pct >= 0], v)))
L <- c(L, nrow_line("Athletes", nrow(main), nrow(near[x_pct < 0]), nrow(near[x_pct >= 0])), "\\midrule",
       "\\multicolumn{7}{l}{\\textit{Outcomes (championships 1983--2022)}} \\\\")
mainF <- main[followup_ok == 1]; nearF <- near[followup_ok == 1]
for (v in ovars) L <- c(L, sprintf("%s & %s & %s & %s \\\\", lab[v], dsum(mainF, v), dsum(nearF[x_pct < 0], v), dsum(nearF[x_pct >= 0], v)))
L <- c(L, nrow_line("Athletes", nrow(mainF), nrow(nearF[x_pct < 0]), nrow(nearF[x_pct >= 0])), "\\bottomrule", "\\end{tabular}")
write_tab("tab_descriptives.tex", L)

## ---- Numeric macros -------------------------------------------------------------------------------
cr <- fread("../data/clean/championship_results.csv", colClasses = list(character = "aa_id"))
cr <- cr[comp_year != 2024]
mac <- function(name, val) sprintf("\\newcommand{\\%s}{%s}", name, val)
g <- function(o, l, what = "est", fmt = f3) { r <- est[outcome == o & label == l][1]; if (is.na(r$est)) "--" else fmt(r[[what]]) }
M <- c(mac("NResults", format(nrow(cr), big.mark = ",")), mac("NAthletes", format(uniqueN(cr$aa_id), big.mark = ",")),
       mac("NChamps", uniqueN(cr[, paste(comp_year, comp_type)])), mac("NRD", format(nrow(rd), big.mark = ",")),
       mac("NMain", format(nrow(main), big.mark = ",")), mac("NMainAth", format(uniqueN(main$aa_id), big.mark = ",")),
       mac("NMainH", format(nrow(main[followup_ok == 1]), big.mark = ",")),
       mac("NSec", format(nrow(first_obs(rd[pre_final == 0 & first_heat == 1])), big.mark = ",")),
       mac("NMainRounds", format(nrow(main_all), big.mark = ",")),
       mac("NMainRepeat", format(main_all[, .N, by = aa_id][N > 1, .N], big.mark = ",")),
       mac("NMainDropped", format(nrow(main_all) - nrow(main), big.mark = ",")),
       mac("MismatchPct", f2(100 * main[, mean(D != above)])),
       mac("FSest", g("D", "First stage")), mac("FSh", g("D", "First stage", "h", f2)), mac("DescH", f2(h_desc)),
       mac("NAppeal", nrow(fread("../output/tables/appeal_advancers_excluded.csv"))),
       mac("NMainCells", format(uniqueN(main$cell), big.mark = ",")))
dqv <- fread("../data/verification/retroactive_dq_advancers.csv")[comp_year != 2024]
M <- c(M, mac("NDQAdv", nrow(dqv)), mac("NDQRec", dqv[recovered == TRUE, .N]),
       mac("NDQDoping", dqv[grepl("anti-doping", dq_type), .N]), mac("NDQInferred", dqv[grepl("inferred", dq_type), .N]),
       mac("NDQMain", main[dq_recovered == 1, .N]), mac("NDQMainCells", uniqueN(main[dq_cell == 1]$cell)),
       mac("NDQUnrecCells", uniqueN(main[dq_unrec == 1]$cell)))
# Non-advancers listed as DQ (15_recover_dq_marks.R): later anti-doping annulments get their original times restored
dqn <- fread("../data/verification/retroactive_dq_nonadvancers.csv")[comp_year != 2024]
afn <- fread("../data/clean/audit_all_finishers.csv", select = c("dq_nonadv_rec", "comp_year"))
M <- c(M, mac("NDQNonAdv", nrow(dqn)), mac("NDQNonAdvDoping", dqn[grepl("anti-doping|inferred", dq_type), .N]),
       mac("NDQNonAdvRest", afn[dq_nonadv_rec == 1, .N]))
for (o in c("persist_h", "improve_h", "active_t1", "improve_t1", "glob_h", "glob_next", "final_later_h", "glob_disc_h", "score_change_h", "persist_h_any", "pct_change_h", "post_obs_h")) {
  nm <- gsub("_", "", tools::toTitleCase(o)); nm <- gsub("[0-9]", "", nm)
  nm <- paste0(nm, c(persist_h = "", improve_h = "", active_t1 = "One", improve_t1 = "One", glob_h = "", glob_next = "", final_later_h = "",
                     glob_disc_h = "", score_change_h = "", persist_h_any = "", pct_change_h = "", post_obs_h = "")[o])
  M <- c(M, mac(paste0(nm, "Est"), g(o, "Primary")), mac(paste0(nm, "Lo"), g(o, "Primary", "ci_lo")), mac(paste0(nm, "Hi"), g(o, "Primary", "ci_hi")),
         mac(paste0(nm, "Mean"), g(o, "Primary", "mean_below")), mac(paste0(nm, "P"), g(o, "Primary", "p_rob")),
         mac(paste0(nm, "CovEst"), g(o, "Primary + covariates")), mac(paste0(nm, "CovLo"), g(o, "Primary + covariates", "ci_lo")),
         mac(paste0(nm, "CovHi"), g(o, "Primary + covariates", "ci_hi")),
         mac(paste0(nm, "SecEst"), g(o, "Secondary: advance to next round")), mac(paste0(nm, "SecLo"), g(o, "Secondary: advance to next round", "ci_lo")),
         mac(paste0(nm, "SecHi"), g(o, "Secondary: advance to next round", "ci_hi")),
         mac(paste0(nm, "AllEst"), g(o, "All heats")), mac(paste0(nm, "AllLo"), g(o, "All heats", "ci_lo")), mac(paste0(nm, "AllHi"), g(o, "All heats", "ci_hi")))
}
for (v in c("n_prev_champs", "age", "years_since_first_champ", "career_years", "pre_score")) {
  nm <- c(n_prev_champs = "BalPrev", age = "BalAge", years_since_first_champ = "BalFirst", career_years = "BalCareer", pre_score = "BalScore")[v]
  M <- c(M, mac(paste0(nm, "Est"), g(v, "Balance")), mac(paste0(nm, "P"), g(v, "Balance", "p_rob")), mac(paste0(nm, "Mean"), g(v, "Balance", "mean_below", f2)),
         mac(paste0(nm, "Lo"), g(v, "Balance", "ci_lo", f2)), mac(paste0(nm, "Hi"), g(v, "Balance", "ci_hi", f2)),
         mac(paste0(nm, "HalfP"), g(v, "Balance: half bandwidth", "p_rob")), mac(paste0(nm, "TwiceP"), g(v, "Balance: twice bandwidth", "p_rob")))
}
# Raw (non-causal) gaps between finalists and non-finalists in the primary sample with follow-up: the "persistence of
# success" that the RD estimates separate from the causal effect of succeeding
mR <- main[followup_ok == 1]
pctm <- function(v, d) formatC(100 * mean(mR[D == d][[v]], na.rm = TRUE), format = "f", digits = 0)
M <- c(M, mac("RawFinalFin", pctm("final_later_h", 1)), mac("RawFinalNon", pctm("final_later_h", 0)),
       mac("RawPersistFin", f2(mean(mR[D == 1]$persist_h, na.rm = TRUE))), mac("RawPersistNon", f2(mean(mR[D == 0]$persist_h, na.rm = TRUE))),
       mac("RawFinalGap", f3(mean(mR[D == 1]$final_later_h, na.rm = TRUE) - mean(mR[D == 0]$final_later_h, na.rm = TRUE))))
# Covariates with missing values (set to zero and flagged in the covariate-adjusted estimates): share missing in the
# primary sample with four seasons of follow-up, written as a phrase for the text
cov_lab <- c(age = "age", career_years = "years since the first recorded season", years_since_first_champ = "years since the first global championship",
             n_prev_champs = "prior global championships", female = "sex", n_prior_seasons = "prior seasons with a season's best in the event",
             pb_gap_pct = "the pre-championship best relative to the cutoff", pre_score = "pre-championship scoring-table points")
mH <- main[followup_ok == 1]
miss <- sort(sapply(intersect(names(cov_lab), names(mH)), function(v) 100 * mean(is.na(mH[[v]]))), decreasing = TRUE)
miss <- miss[miss > 0]
miss_txt <- paste0(cov_lab[names(miss)], " (", formatC(miss, format = "f", digits = 1), " percent)")
miss_txt <- if (length(miss_txt) > 1) paste0(paste(head(miss_txt, -1), collapse = ", "), ", and ", tail(miss_txt, 1)) else miss_txt
M <- c(M, mac("CovMissingText", miss_txt), mac("CovMissingN", length(miss)))
# Balance summary: how many characteristics differ at p < 0.10, whether their robust 95% CIs include zero, and the same
# counts at half and twice the MSE-optimal bandwidth
bal <- est[label == "Balance"]; balH <- est[label == "Balance: half bandwidth"]; balD <- est[label == "Balance: twice bandwidth"]
nsig <- function(b) sum(b$p_rob < 0.10, na.rm = TRUE)
M <- c(M, mac("BalNVars", nrow(bal)), mac("BalNSigTen", nsig(bal)), mac("BalNSigFive", sum(bal$p_rob < 0.05, na.rm = TRUE)),
       mac("BalNSigTenCIZero", sum(bal$p_rob < 0.10 & bal$ci_lo <= 0 & bal$ci_hi >= 0, na.rm = TRUE)),
       mac("BalNSigHalf", nsig(balH)), mac("BalNSigTwice", nsig(balD)), mac("BalNSigTwiceFive", sum(balD$p_rob < 0.05, na.rm = TRUE)))
M <- c(M, mac("DensHOneP", f3(dens[sample == "First heat, round before final", p_jk])), mac("DensLastP", f3(dens[sample == "Last heat, round before final", p_jk])))
## ---- Table: exploratory heterogeneity by era and round of qualification ------------------------------
if (file.exists("../output/tables/het_era_round.csv")) {
  er <- fread("../output/tables/het_era_round.csv"); ed <- fread("../output/tables/het_era_round_diff.csv")
  cells <- c("Era: 1983-1991, advance from an early round", "Era: 1983-1991, qualify for the final",
             "Era: 2000-2025, advance from an early round", "Era: 2000-2025, qualify for the final from a semifinal")
  eo <- intersect(c("persist_h", "glob_h", "glob_share_h", "glob_next", "improve_h", "final_later_h"), unique(er$outcome))
  cell <- function(o, l) { r <- er[outcome == o & label == l][1]; if (is.na(r$est)) return(c("", "", ""))
    c(paste0(f3(r$est), stars(r$p_rob)), ci(r$ci_lo, r$ci_hi), sprintf("%s; %d/%d", f2(r$mean_below), r$n_left, r$n_right)) }
  L <- c("\\begin{tabular}{L{3.7cm}*{5}{c}}", "\\toprule",
         " & \\multicolumn{2}{c}{1983--1991} & \\multicolumn{2}{c}{2000--2025} & \\\\", "\\cmidrule(lr){2-3}\\cmidrule(lr){4-5}",
         " & (a) Early round & (b) Final & (c) Early round & (d) Final from SF & (d) $-$ (a) \\\\", "\\midrule")
  for (o in eo) { cc <- lapply(cells, function(l) cell(o, l)); d <- ed[outcome == o][1]
    dd <- if (is.na(d$diff)) c("", "") else c(paste0(f3(d$diff), stars(d$p_diff)), ci(d$diff_lo, d$diff_hi))
    L <- c(L, sprintf("%s & %s & %s \\\\", slab(lab[o], "3.7cm"), paste(sapply(cc, `[`, 1), collapse = " & "), dd[1]),
           sprintf(" & %s & %s \\\\", paste(sapply(cc, `[`, 2), collapse = " & "), dd[2]),
           sprintf(" & %s & \\\\[6pt]", paste(sapply(cc, `[`, 3), collapse = " & "))) }
  fsrow <- function(col, fmt) sapply(cells, function(l) { r <- er[outcome == "D" & label == paste(l, "(first stage)")][1]; if (is.na(r$est)) "" else fmt(r[[col]]) })
  L <- c(L, "\\midrule", sprintf("First stage & %s & \\\\", paste(fsrow("est", f3), collapse = " & ")),
         sprintf("Athletes & %s & \\\\", paste(fsrow("N", function(x) format(x, big.mark = ",")), collapse = " & ")), "\\bottomrule", "\\end{tabular}")
  write_tab("tab_het_era.tex", L)
  ge <- function(o, l, col = "est") { v <- er[outcome == o & label == l][[col]][1]; if (is.null(v) || is.na(v)) "--" else f2(v) }
  gd <- function(o, col) { v <- ed[outcome == o][[col]][1]; if (is.null(v) || is.na(v)) "--" else f2(v) }
  M <- c(M, mac("NEraEarly", format(er[outcome == "D" & label == paste(cells[1], "(first stage)"), N][1], big.mark = ",")),
         mac("NEraLate", format(er[outcome == "D" & label == paste(cells[4], "(first stage)"), N][1], big.mark = ",")),
         mac("EraEarlyGlob", ge("glob_h", cells[1])), mac("EraEarlyGlobLo", ge("glob_h", cells[1], "ci_lo")), mac("EraEarlyGlobHi", ge("glob_h", cells[1], "ci_hi")),
         mac("EraLateGlob", ge("glob_h", cells[4])), mac("EraLateGlobLo", ge("glob_h", cells[4], "ci_lo")), mac("EraLateGlobHi", ge("glob_h", cells[4], "ci_hi")),
         mac("EraEarlyShare", ge("glob_share_h", cells[1])), mac("EraLateShare", ge("glob_share_h", cells[4])),
         mac("EraDiffGlob", gd("glob_h", "diff")), mac("EraDiffGlobLo", gd("glob_h", "diff_lo")), mac("EraDiffGlobHi", gd("glob_h", "diff_hi")),
         mac("EraDiffGlobP", gd("glob_h", "p_diff")),
         mac("EraDiffShare", gd("glob_share_h", "diff")), mac("EraDiffShareLo", gd("glob_share_h", "diff_lo")), mac("EraDiffShareHi", gd("glob_share_h", "diff_hi")))
}
## ---- Table: exploratory contrasts by event type and championship (Appendix B.1) ---------------------------
if (file.exists("../output/tables/het_material.csv")) {
  mr <- fread("../output/tables/het_material.csv"); md <- fread("../output/tables/het_material_diff.csv")
  mcell <- function(o, l) { r <- mr[outcome == o & label == l][1]; if (is.na(r$est)) return(c("", "", ""))
    c(paste0(f3(r$est), stars(r$p_rob)), ci(r$ci_lo, r$ci_hi), sprintf("%s; %d/%d", f2(r$mean_below), r$n_left, r$n_right)) }
  mdc <- function(o, cn) { d <- md[outcome == o & contrast == cn][1]; if (is.na(d$diff)) return(c("", "", "")) else c(paste0(f3(d$diff), stars(d$p_diff)), ci(d$diff_lo, d$diff_hi), "") }
  mcols <- c("Mat: 8-lane finals (100 m to 800 m)", "Mat: Distance finals (1500 m and up)", "D:8-lane minus distance finals",
             "Mat: World Championships", "Mat: Olympic Games", "D:Olympic Games minus World Championships")
  lab_m <- c(persist_h = "Seasons internationally active (0--4)", glob_h = "Later global championships", pct_change_h = "\\% change in best time (+ = faster)",
             improve_h = "Improves pre-championship PB", final_later_h = "Reaches a later global final")
  L <- c("\\setlength{\\tabcolsep}{3pt}\\begin{tabular}{L{2.7cm}*{6}{c}}", "\\toprule",
         " & \\multicolumn{3}{c}{A. Event type} & \\multicolumn{3}{c}{B. Championship} \\\\", "\\cmidrule(lr){2-4}\\cmidrule(lr){5-7}",
         " & 100--800 m & 1500 m and up & Difference & World Ch. & Olympics & Difference \\\\", "\\midrule")
  for (o in intersect(names(lab_m), mr$outcome)) { cc <- lapply(mcols, function(k) if (startsWith(k, "D:")) mdc(o, sub("^D:", "", k)) else mcell(o, k))
    L <- c(L, sprintf("%s & %s \\\\", slab(lab_m[o], "2.7cm"), paste(sapply(cc, `[`, 1), collapse = " & ")), sprintf(" & %s \\\\", paste(sapply(cc, `[`, 2), collapse = " & ")),
           sprintf(" & %s \\\\[6pt]", paste(sapply(cc, `[`, 3), collapse = " & "))) }
  nfs <- sapply(mcols, function(k) if (startsWith(k, "D:")) "" else format(mr[outcome == "D" & label == paste(k, "(first stage)"), N][1], big.mark = ","))
  L <- c(L, "\\midrule", sprintf("Athletes & %s \\\\", paste(nfs, collapse = " & ")), "\\bottomrule", "\\end{tabular}")
  write_tab("tab_het_material.tex", L)
  mg <- function(cn, o, v) { x <- md[contrast == cn & outcome == o][[v]][1]; if (is.null(x) || is.na(x)) "--" else f2(x) }
  edd <- fread("../output/tables/het_era_round_diff.csv")
  M <- c(M, mac("MatLanePersist", mg("8-lane minus distance finals", "persist_h", "diff")), mac("MatLanePersistLo", mg("8-lane minus distance finals", "persist_h", "diff_lo")),
         mac("MatLanePersistHi", mg("8-lane minus distance finals", "persist_h", "diff_hi")), mac("MatLanePersistP", f3(md[contrast == "8-lane minus distance finals" & outcome == "persist_h", p_diff])),
         mac("MatOGGlob", mg("Olympic Games minus World Championships", "glob_h", "diff")), mac("MatOGGlobLo", mg("Olympic Games minus World Championships", "glob_h", "diff_lo")),
         mac("MatOGGlobHi", mg("Olympic Games minus World Championships", "glob_h", "diff_hi")), mac("MatOGGlobP", f3(md[contrast == "Olympic Games minus World Championships" & outcome == "glob_h", p_diff])),
         mac("NMatDiff", nrow(md)), mac("NMatSigFive", numword(sum(md$p_diff < 0.05))), mac("NMechDiff", nrow(md) + nrow(edd)),
         mac("NMechSigFive", numword(sum(md$p_diff < 0.05) + sum(edd$p_diff < 0.05), cap = TRUE)))
  # field sizes in finals (championships through 2022)
  fz <- cr[round == "F" & comp_year <= 2022, .N, by = .(comp_year, comp_type, sex, discipline)][, l8 := discipline %in% c("100m", "200", "400", "100H", "110H", "400H", "800")]
  M <- c(M, mac("FinalEightShare", formatC(100 * fz[l8 == TRUE, mean(N == 8)], format = "f", digits = 0)), mac("FinalDistMin", fz[l8 == FALSE, min(N)]),
         mac("FinalDistMedian", fz[l8 == FALSE, median(N)]))
}

## ---- Lee bounds for the percent change in best time ----------------------------------------------
if (file.exists("../output/tables/lee_bounds.csv")) {
  lb <- fread("../output/tables/lee_bounds.csv")
  for (smp in c("Primary", "Secondary: advance to next round")) { r <- lb[label == smp][1]; pre <- if (smp == "Primary") "LeeP" else "LeeS"
    M <- c(M, mac(paste0(pre, "Lower"), f2(r$lower)), mac(paste0(pre, "Upper"), f2(r$upper)), mac(paste0(pre, "Lo"), f2(r$ci_lo)),
           mac(paste0(pre, "Hi"), f2(r$ci_hi)), mac(paste0(pre, "Trim"), f2(100 * r$p_trim)), mac(paste0(pre, "QBelow"), f2(100 * r$q_below)),
           mac(paste0(pre, "QAbove"), f2(100 * r$q_above))) }
  r <- lb[label == "Het: Older (at or above sex-specific median age)"][1]
  if (nrow(r) && !is.na(r$lower)) M <- c(M, mac("LeeOLower", f2(min(r$lower, r$upper))), mac("LeeOUpper", f2(max(r$lower, r$upper))), mac("LeeOLo", f2(r$ci_lo)), mac("LeeOHi", f2(r$ci_hi)))
  L <- c("\\setlength{\\tabcolsep}{4pt}\\begin{tabular}{L{3.3cm}*{5}{c}}", "\\toprule",
         "Sample & \\multicolumn{2}{c}{Share recording a time (\\%)} & Trimmed & Bounds & 95\\% CI \\\\ \\cmidrule(lr){2-3}",
         " & Below & Above & (\\% of side) & & \\\\", "\\midrule")
  for (i in seq_len(nrow(lb))) { r <- lb[i]
    L <- c(L, sprintf("%s & %s & %s & %s (%s) & [%s, %s] & [%s, %s] \\\\", c(Primary = "Primary: reaching the final", "Secondary: advance to next round" = "Secondary: advancing from an earlier round",
                        "Het: Women" = "\\quad Women", "Het: Men" = "\\quad Men", "Het: Younger (below sex-specific median age)" = "\\quad Younger",
                        "Het: Older (at or above sex-specific median age)" = "\\quad Older",
                        "Het: First global final" = "\\quad First global final", "Het: Prior global final" = "\\quad Prior global final")[r$label],
                      f2(100 * r$q_below), f2(100 * r$q_above), f2(100 * r$p_trim), r$trimmed_side, f2(min(r$lower, r$upper)), f2(max(r$lower, r$upper)), f2(r$ci_lo), f2(r$ci_hi)))
    if (r$label == "Secondary: advance to next round") L <- c(L, "\\midrule", "\\multicolumn{6}{l}{\\textit{Primary sample, by subgroup}} \\\\") }
  L <- c(L, "\\bottomrule", "\\end{tabular}")
  write_tab("tab_lee.tex", L)
}

## ---- Tables: heterogeneity by sex and age --------------------------------------------------------
if (file.exists("../output/tables/het_sex_age.csv")) {
  hr <- fread("../output/tables/het_sex_age.csv"); hd <- fread("../output/tables/het_sex_age_diff.csv"); hi <- fread("../output/tables/het_sex_age_interaction.csv")
  hcell <- function(o, l) { r <- hr[outcome == o & label == l][1]; if (is.na(r$est)) return(c("", "", ""))
    c(paste0(f3(r$est), stars(r$p_rob)), ci(r$ci_lo, r$ci_hi), sprintf("%s; %d/%d", f2(r$mean_below), r$n_left, r$n_right)) }
  # difference columns: estimate and CI; the Romano-Wolf adjusted p-values are summarized in the table notes (RWMinP* macros)
  hdc <- function(o, cn) { d <- hd[outcome == o & contrast == cn][1]; if (is.na(d$diff)) return(c("", "", ""))
    c(paste0(f3(d$diff), stars(d$p_diff)), ci(d$diff_lo, d$diff_hi), "") }
  # columns: list of group labels or contrasts ("D:" prefix)
  lab_s <- c(persist_h = "Seasons internationally active (0--4)", improve_h = "Improves pre-championship PB",
             pct_change_h = "\\% change in best time (+ = faster)", glob_h = "Later global championships",
             final_later_h = "Reaches a later global final", post_obs_h = "Records a later time in the event")
  # smash_w: if set, the outcome label is set in a zero-height box of that width, so a wrapped label runs down beside the
  # CI row instead of stretching the estimate row; blocks are then separated by 6pt. NULL keeps the plain layout.
  het_tab <- function(cols, outs, smash_w = NULL) {
    L <- character(0)
    for (o in outs) { cc <- lapply(cols, function(k) if (startsWith(k, "D:")) hdc(o, sub("^D:", "", k)) else hcell(o, k))
      lbl <- if (is.null(smash_w)) lab_s[o] else sprintf("\\smash{\\parbox[t]{%s}{\\raggedright %s}}", smash_w, lab_s[o])
      L <- c(L, sprintf("%s & %s \\\\", lbl, paste(sapply(cc, `[`, 1), collapse = " & ")),
             sprintf(" & %s \\\\", paste(sapply(cc, `[`, 2), collapse = " & ")),
             sprintf(" & %s \\\\[%s]", paste(sapply(cc, `[`, 3), collapse = " & "), if (is.null(smash_w)) "3pt" else "6pt")) }
    L }
  fsN <- function(cols) paste(sapply(cols, function(k) if (startsWith(k, "D:")) "" else format(hr[outcome == "D" & label == paste(k, "(first stage)"), N][1], big.mark = ",")), collapse = " & ")
  # persistence first, then performance led by the percent change in best time
  main_y <- intersect(c("persist_h", "glob_h", "pct_change_h", "improve_h", "final_later_h"), unique(hr$outcome))
  app_y <- intersect(c("persist_h", "glob_h", "pct_change_h", "post_obs_h", "improve_h", "final_later_h"), unique(hr$outcome))
  c_main <- c("Het: Women", "Het: Men", "D:Women minus men", "Het: Younger (below sex-specific median age)", "Het: Older (at or above sex-specific median age)", "D:Older minus younger")
  L <- c("\\setlength{\\tabcolsep}{3pt}\\begin{tabular}{L{2.7cm}*{6}{c}}", "\\toprule",
         " & \\multicolumn{3}{c}{Sex} & \\multicolumn{3}{c}{Age} \\\\", "\\cmidrule(lr){2-4}\\cmidrule(lr){5-7}",
         " & Women & Men & Difference & Younger & Older & Difference \\\\", "\\midrule", het_tab(c_main, main_y, "2.7cm"),
         "\\midrule", sprintf("Athletes & %s \\\\", fsN(c_main)), "\\bottomrule", "\\end{tabular}")
  write_tab("tab_het_sexage.tex", L)
  c_cell <- c("Het: Younger women", "Het: Older women", "D:Older minus younger: women", "Het: Younger men", "Het: Older men", "D:Older minus younger: men")
  L <- c("\\setlength{\\tabcolsep}{3pt}\\begin{tabular}{L{2.7cm}*{6}{c}}", "\\toprule",
         " & \\multicolumn{3}{c}{Women} & \\multicolumn{3}{c}{Men} \\\\", "\\cmidrule(lr){2-4}\\cmidrule(lr){5-7}",
         " & Younger & Older & Difference & Younger & Older & Difference \\\\", "\\midrule", het_tab(c_cell, app_y, "2.7cm"),
         "\\midrule", sprintf("Athletes & %s \\\\", fsN(c_cell)), "\\bottomrule", "\\end{tabular}")
  write_tab("tab_het_sexage_cells.tex", L)
  c_band <- c("Het: Age under 23", "Het: Age 23-27", "Het: Age 28 and older", "D:28 and older minus under 23")
  ic <- c("Women minus men (interaction)", "Older minus younger (interaction)", "Per year of age, centered at sex-specific median (interaction)")
  L <- c("\\begin{tabular}{L{3.8cm}*{4}{c}}", "\\toprule", "\\multicolumn{5}{l}{\\textit{A. Fixed age bands (split samples)}} \\\\",
         " & Under 23 & 23--27 & 28 and older & 28+ minus under 23 \\\\", "\\midrule", het_tab(c_band, app_y, "3.8cm"),
         sprintf("Athletes & %s \\\\", fsN(c_band)), "\\midrule",
         "\\multicolumn{5}{l}{\\textit{B. Pooled interaction models at the primary bandwidth}} \\\\",
         " & Women $-$ men & Older $-$ younger & Per year of age & \\\\", "\\midrule")
  for (o in app_y) { rr <- lapply(ic, function(k) { r <- hi[outcome == o & contrast == k][1]; if (is.na(r$diff)) c("", "") else c(paste0(f3(r$diff), stars(r$p)), ci(r$lo, r$hi)) })
    nn <- hi[outcome == o][1]$N
    L <- c(L, sprintf("%s & %s & \\\\", slab(lab_s[o], "3.8cm"), paste(sapply(rr, `[`, 1), collapse = " & ")),
           sprintf(" & %s & $N = %s$ \\\\[4pt]", paste(sapply(rr, `[`, 2), collapse = " & "), ifelse(is.na(nn), "", nn))) }
  L <- c(L, "\\bottomrule", "\\end{tabular}")
  write_tab("tab_het_sexage_rob.tex", L)
  # experience: first global final vs. prior global final; alternative definition by any prior global championship
  c_exp <- c("Het: First global final", "Het: Prior global final", "D:Prior final minus first final",
             "Het: First global championship", "Het: Prior global championship", "D:Prior championship minus first championship")
  L <- c("\\setlength{\\tabcolsep}{3pt}\\begin{tabular}{L{2.7cm}*{6}{c}}", "\\toprule",
         " & \\multicolumn{3}{c}{Earlier global final} & \\multicolumn{3}{c}{Earlier global championship} \\\\", "\\cmidrule(lr){2-4}\\cmidrule(lr){5-7}",
         " & None & Yes & Difference & None & Yes & Difference \\\\", "\\midrule", het_tab(c_exp, app_y, "2.7cm"),
         "\\midrule", sprintf("Athletes & %s \\\\", fsN(c_exp)), "\\bottomrule", "\\end{tabular}")
  write_tab("tab_het_exp.tex", L)
  hg <- function(o, l, col = "est") { v <- hr[outcome == o & label == l][[col]][1]; if (is.null(v) || is.na(v)) "--" else f2(v) }
  hgd <- function(o, cn, col) { v <- hd[outcome == o & contrast == cn][[col]][1]; if (is.null(v) || is.na(v)) "--" else f2(v) }
  hgi <- function(o, cn, col) { v <- hi[outcome == o & contrast == cn][[col]][1]; if (is.null(v) || is.na(v)) "--" else f2(v) }
  YO <- c("Het: Younger (below sex-specific median age)", "Het: Older (at or above sex-specific median age)")
  ab <- c(persist_h = "Persist", improve_h = "Improve", pct_change_h = "Pct", glob_h = "Glob", final_later_h = "Final")
  for (o in names(ab)) { k <- ab[[o]]
    M <- c(M, mac(paste0("HetW", k), hg(o, "Het: Women")), mac(paste0("HetM", k), hg(o, "Het: Men")),
           mac(paste0("HetWM", k), hgd(o, "Women minus men", "diff")), mac(paste0("HetWM", k, "Lo"), hgd(o, "Women minus men", "diff_lo")),
           mac(paste0("HetWM", k, "Hi"), hgd(o, "Women minus men", "diff_hi")), mac(paste0("HetWM", k, "P"), hgd(o, "Women minus men", "p_diff")),
           mac(paste0("HetY", k), hg(o, YO[1])), mac(paste0("HetY", k, "Lo"), hg(o, YO[1], "ci_lo")), mac(paste0("HetY", k, "Hi"), hg(o, YO[1], "ci_hi")),
           mac(paste0("HetO", k), hg(o, YO[2])), mac(paste0("HetO", k, "Lo"), hg(o, YO[2], "ci_lo")), mac(paste0("HetO", k, "Hi"), hg(o, YO[2], "ci_hi")),
           mac(paste0("HetOY", k), hgd(o, "Older minus younger", "diff")), mac(paste0("HetOY", k, "Lo"), hgd(o, "Older minus younger", "diff_lo")),
           mac(paste0("HetOY", k, "Hi"), hgd(o, "Older minus younger", "diff_hi")), mac(paste0("HetOY", k, "P"), hgd(o, "Older minus younger", "p_diff")),
           mac(paste0("HetIntOY", k), hgi(o, ic[2], "diff")), mac(paste0("HetIntOY", k, "Lo"), hgi(o, ic[2], "lo")),
           mac(paste0("HetIntOY", k, "Hi"), hgi(o, ic[2], "hi")), mac(paste0("HetIntOY", k, "P"), hgi(o, ic[2], "p")), mac(paste0("HetIntAge", k), hgi(o, ic[3], "diff")), mac(paste0("HetIntAge", k, "P"), hgi(o, ic[3], "p")),
           mac(paste0("HetOYM", k), hgd(o, "Older minus younger: men", "diff")), mac(paste0("HetOYM", k, "P"), hgd(o, "Older minus younger: men", "p_diff")),
           mac(paste0("HetOYW", k), hgd(o, "Older minus younger: women", "diff")), mac(paste0("HetOYW", k, "P"), hgd(o, "Older minus younger: women", "p_diff")),
           mac(paste0("HetOW", k), hg(o, "Het: Older women")), mac(paste0("HetOW", k, "Lo"), hg(o, "Het: Older women", "ci_lo")), mac(paste0("HetOW", k, "Hi"), hg(o, "Het: Older women", "ci_hi")),
           mac(paste0("HetBandDiff", k), hgd(o, "28 and older minus under 23", "diff")), mac(paste0("HetBandDiff", k, "P"), hgd(o, "28 and older minus under 23", "p_diff")),
           mac(paste0("HetFF", k), hg(o, "Het: First global final")), mac(paste0("HetFF", k, "Lo"), hg(o, "Het: First global final", "ci_lo")), mac(paste0("HetFF", k, "Hi"), hg(o, "Het: First global final", "ci_hi")),
           mac(paste0("HetPF", k), hg(o, "Het: Prior global final")), mac(paste0("HetPF", k, "Lo"), hg(o, "Het: Prior global final", "ci_lo")), mac(paste0("HetPF", k, "Hi"), hg(o, "Het: Prior global final", "ci_hi")),
           mac(paste0("HetPFF", k), hgd(o, "Prior final minus first final", "diff")), mac(paste0("HetPFF", k, "Lo"), hgd(o, "Prior final minus first final", "diff_lo")),
           mac(paste0("HetPFF", k, "Hi"), hgd(o, "Prior final minus first final", "diff_hi")), mac(paste0("HetPFF", k, "P"), hgd(o, "Prior final minus first final", "p_diff")),
           mac(paste0("HetIntPF", k, "P"), hgi(o, "Prior final minus first final (interaction)", "p"))) }
  hpf <- hr[outcome == "D" & label == "Het: Prior global final (first stage)", N][1]; hff <- hr[outcome == "D" & label == "Het: First global final (first stage)", N][1]
  M <- c(M, mac("NPriorFinal", format(hpf, big.mark = ",")), mac("NFirstFinal", format(hff, big.mark = ",")),
         mac("SharePriorFinal", formatC(100 * hpf / (hpf + hff), format = "f", digits = 0)))
  med <- first_obs(rd[pre_final == 1 & first_heat == 1])[followup_ok == 1, .(m = median(age, na.rm = TRUE)), by = sex]
  M <- c(M, mac("MedAgeW", formatC(med[sex == "F", m], format = "f", digits = 1)), mac("MedAgeM", formatC(med[sex == "M", m], format = "f", digits = 1)),
         # estimates and differences shown in Table 4 (sex and age columns, main outcomes)
         mac("NHetTests", length(c_main) * length(main_y)))
}
# Alternative definitions of persistence (footnote on the 1,100-point threshold; robustness text)
alt <- est[label == "Alternative persistence definition" & grepl("^persist_h", outcome)]
if (nrow(alt)) M <- c(M, mac("AltPersistMin", f2(min(alt$est))), mac("AltPersistMax", f2(max(alt$est))),
                      mac("AltPersistNSig", sum(alt$ci_lo > 0 | alt$ci_hi < 0)), mac("AltPersistN", nrow(alt)))
# Upper limit of the raw-performance CI translated into seconds (10.00 s 100 m; 3:35.00 = 215 s 1500 m)
pu <- est[outcome == "pct_change_h" & label == "Primary"]$ci_hi[1]
M <- c(M, mac("ImprovehHiPP", formatC(100 * est[outcome == "improve_h" & label == "Primary"]$ci_hi[1], format = "f", digits = 0)))
if (length(pu) && !is.na(pu)) M <- c(M, mac("PctchangehHiTwo", f2(pu)), mac("PctHiSecHundred", f2(pu / 100 * 10)), mac("PctHiSecFifteen", formatC(pu / 100 * 215, format = "f", digits = 1)))

## ---- Appendix table: data-construction checks (recommended by the independent data audit) -------------------------
DCR <- list(c("Primary specification", "", "Primary"),
            c("Athletes whose results in the window were later annulled included", "Annulled marks are missing, not zero", "Data: including athletes whose results in the window were later annulled"),
            c("Athletes ever sanctioned for doping excluded (outcomes only)", "Results driven by later-sanctioned athletes", "Data: excluding athletes ever sanctioned for doping (outcomes only)"),
            c("Indoor marks on WA's short-track points", "Scoring indoor marks on the outdoor tables", "Data: indoor marks scored on WA's short-track points"),
            c("Hand-timed marks dropped", "Hand-timed marks (1500 m and up)", "Data: hand-timed marks dropped"),
            c("Rounds with any hand resolution excluded", "Reliance on hand verification", "Data: excluding rounds with any hand resolution"),
            c("Rounds whose rule matches the advancers exactly", "Tolerance in matching documented rules", "Data: rounds whose documented rule matches the advancers exactly"),
            c("Presumed appeal advancers as time qualifiers", "Presumed (undocumented) appeals", "Data: presumed appeal advancers treated as time qualifiers"),
            c("Annulled non-advancers' times not restored", "Recovery of annulled non-advancers' marks", "Data: annulled non-advancers' original times not restored"),
            c("Performance baseline excludes the focal race", "Link between the race and the baseline", "Data: baseline excluding the focal race"),
            c("Performance baseline strictly before the championship", "Link between the race and the baseline", "Data: baseline strictly before the championship"),
            c("Athletes within 0.01\\% of the cutoff excluded", "Ordering of near-ties", "Data: excluding athletes within 0.01% of the cutoff"),
            c("1984--92 Olympic Games excluded", "Secondary source (Olympedia) for these Games", "Data: excluding the 1984-92 Olympic Games"),
            c("Secondary sample", "", "Data: secondary sample"),
            c("Secondary sample, rounds with outcome-ordered ties excluded", "Ties no source can break", "Data: secondary sample, excluding rounds with outcome-ordered ties"))
cell_dc <- function(l, y) { r <- est[label == l & outcome == y]; if (!nrow(r)) return("& ")
  sprintf("%s & %s", paste0(f3(r$est[1]), stars(r$p_rob[1])), ci(r$ci_lo[1], r$ci_hi[1])) }
L <- c("\\setlength{\\tabcolsep}{4pt}\\begin{tabular}{L{4.4cm}L{3.2cm}cccc}", "\\toprule",
       " & & \\multicolumn{2}{c}{Seasons internationally active} & \\multicolumn{2}{c}{Percent change in best time} \\\\",
       "\\cmidrule(lr){3-4}\\cmidrule(lr){5-6}", "Specification & Addresses & Estimate & 95\\% CI & Estimate & 95\\% CI \\\\", "\\midrule")
for (r in DCR) { if (r[1] == "Secondary sample") L <- c(L, "\\midrule")
  L <- c(L, sprintf("%s & %s & %s & %s \\\\", r[1], r[2], cell_dc(r[3], "persist_h"), cell_dc(r[3], "pct_change_h"))) }
L <- c(L, "\\bottomrule", "\\end{tabular}")
write_tab("tab_datacheck.tex", L)
# Robustness summary in Section 5.3: the specifications in Figure 3 (same filter as the coefficient plot in 09)
cpm <- est[outcome %in% c("persist_h", "glob_h", "improve_h", "final_later_h") & !grepl("^Secondary|^Era|^Het|^Data: |fuzzy|Placebo|Balance|First stage|Alternative", label) & !grepl("^Primary", label)]
pi <- cpm[outcome %in% c("persist_h", "improve_h")]; gl <- cpm[outcome == "glob_h"]
sgn <- function(d) sum(d$ci_lo > 0 | d$ci_hi < 0)
og <- cpm[outcome == "glob_h" & label == "Olympic Games"]; wc <- cpm[outcome == "glob_h" & label == "World Championships"]
M <- c(M, mac("RobPersistMin", f2(min(pi[outcome == "persist_h", est]))), mac("RobPersistMax", f2(max(pi[outcome == "persist_h", est]))),
       mac("RobImproveMin", f2(min(pi[outcome == "improve_h", est]))), mac("RobImproveMax", f2(max(pi[outcome == "improve_h", est]))),
       mac("RobPINSig", sgn(pi)), mac("RobPIN", nrow(pi)), mac("RobGlobMin", f2(min(gl$est))), mac("RobGlobMax", f2(max(gl$est))),
       mac("RobGlobNSig", sgn(gl)), mac("RobGlobN", nrow(gl)),
       mac("RobGlobOG", f2(og$est[1])), mac("RobGlobOGLo", f2(og$ci_lo[1])), mac("RobGlobOGHi", f2(og$ci_hi[1])),
       mac("RobGlobWC", f2(wc$est[1])), mac("RobGlobWCLo", f2(wc$ci_lo[1])), mac("RobGlobWCHi", f2(wc$ci_hi[1])))
numword <- function(n, cap = FALSE) { w <- c("none", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten")
  s <- if (n <= 10) w[n + 1] else as.character(n); if (cap) paste0(toupper(substr(s, 1, 1)), substr(s, 2, nchar(s))) else s }
M <- c(M, mac("RobPINSigText", numword(sgn(pi))), mac("RobGlobNSigText", numword(sgn(gl), cap = TRUE)))
dcl <- est[grepl("^Data: ", label) & !grepl("secondary sample", label) & outcome %in% c("persist_h", "pct_change_h")]   # primary-sample checks
dcn <- if (file.exists("../output/tables/data_check_counts.csv")) fread("../output/tables/data_check_counts.csv") else data.table(item = character(), n = integer())
gn <- function(i) { v <- dcn[item == i, n]; if (length(v)) v[1] else NA }
dge <- function(l, y, v = "est") { r <- est[label == l & outcome == y][[v]]; if (length(r)) f2(r[1]) else "" }
M <- c(M, mac("NDataChecks", length(DCR) - 3), mac("NDataCheckSig", sum(dcl$ci_lo > 0 | dcl$ci_hi < 0)),
       mac("DataCheckSigText", numword(sum(dcl$ci_lo > 0 | dcl$ci_hi < 0))), mac("NDataCheckTen", numword(sum(dcl$p_rob < 0.1))), mac("NDataCheckTenNeg", sum(dcl$p_rob < 0.1 & dcl$est < 0)), mac("NDonutTotal", gn("donut_left") + gn("donut_right")),
       mac("DataPersistMin", f2(min(dcl[outcome == "persist_h", est]))), mac("DataPersistMax", f2(max(dcl[outcome == "persist_h", est]))),
       mac("DataPctMin", f2(min(dcl[outcome == "pct_change_h", est]))), mac("DataPctMax", f2(max(dcl[outcome == "pct_change_h", est]))),
       mac("NAnnulWindow", gn("annul_window")), mac("NSanctionedBwL", gn("sanctioned_bw_left")), mac("NSanctionedBwR", gn("sanctioned_bw_right")),
       mac("NDonutL", gn("donut_left")), mac("NDonutR", gn("donut_right")), mac("NOldOG", gn("old_og")),
       mac("DonutPersist", dge("Data: excluding athletes within 0.01% of the cutoff", "persist_h")),
       mac("DonutPct", dge("Data: excluding athletes within 0.01% of the cutoff", "pct_change_h")),
       mac("InclAnnulPersist", dge("Data: including athletes whose results in the window were later annulled", "persist_h")),
       mac("InclAnnulPct", dge("Data: including athletes whose results in the window were later annulled", "pct_change_h")))
if (file.exists("../output/tables/appeal_exclusions_split.csv")) { ap <- fread("../output/tables/appeal_exclusions_split.csv")[comp_year != 2024]
  M <- c(M, mac("NAppealDoc", ap[grepl("^documented", basis), .N]), mac("NAppealPresumed", ap[grepl("^presumed", basis), .N])) }
## ---- Referee-response tables: balance in other samples, inference, composition, final placings --
mH <- main[followup_ok == 1]; h_p <- est[outcome == "persist_h" & label == "Primary"]$h[1]
# Appendix table: balance in alternative samples
bal_s <- c("Balance: all championships" = "All championships, 1983--2025", "Balance: no prior global final" = "No prior global final",
           "Balance: one random appearance per athlete" = "One random appearance")
jl <- c("Balance: all championships" = "All championships (1983-2025)", "Balance: no prior global final" = "No prior global final",
        "Balance: one random appearance per athlete" = "One random appearance per athlete")
L <- c("\\begin{tabular}{L{4.6cm}ccc}", "\\toprule", sprintf("Pre-determined characteristic & %s \\\\", paste(bal_s, collapse = " & ")), "\\midrule")
bal_v <- intersect(c("age", "career_years", "years_since_first_champ", "n_prev_champs", "female", "n_prior_seasons", "pb_gap_pct", "pre_score"), unique(est[label == "Balance", outcome]))
for (o in bal_v) { cc <- lapply(names(bal_s), function(l) { r <- est[outcome == o & label == l][1]; if (is.na(r$est)) c("", "") else c(paste0(f3(r$est), stars(r$p_rob)), ci(r$ci_lo, r$ci_hi)) })
  L <- c(L, sprintf("%s & %s \\\\", slab(lab[o], "4.6cm"), paste(sapply(cc, `[`, 1), collapse = " & ")), sprintf(" & %s \\\\[4pt]", paste(sapply(cc, `[`, 2), collapse = " & "))) }
jrow <- sapply(names(bal_s), function(l) { r <- jb[sample == jl[l]]; if (!nrow(r)) "" else sprintf("$\\chi^2(%d) = %s$, $p = %s$", r$df, f2(r$chi2), f3(r$p)) })
nrow_s <- sapply(names(bal_s), function(l) { r <- est[outcome == "age" & label == l][1]; format(r$N, big.mark = ",") })
L <- c(L, "\\midrule", sprintf("Joint test & %s \\\\", paste(jrow, collapse = " & ")), sprintf("Athletes & %s \\\\", paste(nrow_s, collapse = " & ")), "\\bottomrule", "\\end{tabular}")
write_tab("tab_balance_alt.tex", L)

# Appendix table: alternative inference
inf <- fread("../output/tables/inference.csv")
inf_cols <- c("Robust bias-corrected (primary)", "Clustered by round", "Clustered by championship", "Honest (rule-of-thumb M)", "Honest (twice the rule-of-thumb M)")
L <- c("\\setlength{\\tabcolsep}{3pt}\\begin{tabular}{L{3.9cm}*{5}{c}}", "\\toprule",
       " & \\multicolumn{3}{c}{Local linear (rdrobust)} & \\multicolumn{2}{c}{Honest} \\\\ \\cmidrule(lr){2-4}\\cmidrule(lr){5-6}",
       " & & \\multicolumn{2}{c}{Clustered by} & & \\\\ \\cmidrule(lr){3-4}",
       "Outcome & Robust & Round & Championship & $M$ & $2M$ \\\\", "\\midrule")
for (o in intersect(main_out, inf$outcome)) { cc <- lapply(inf_cols, function(l) { r <- inf[outcome == o & label == l][1]; if (is.na(r$est)) c("", "") else c(paste0(f3(r$est), stars(r$p_rob)), ci(r$ci_lo, r$ci_hi)) })
  if (o == main_out[1]) L <- c(L, "\\multicolumn{6}{l}{\\textit{Persistence}} \\\\")
  if (o == "pct_change_h") L <- c(L, "\\midrule", "\\multicolumn{6}{l}{\\textit{Performance}} \\\\")
  L <- c(L, sprintf("%s & %s \\\\", slab(lab[o], "3.9cm"), paste(sapply(cc, `[`, 1), collapse = " & ")), sprintf(" & %s \\\\[4pt]", paste(sapply(cc, `[`, 2), collapse = " & "))) }
L <- c(L, "\\midrule", sprintf("Clusters & & %s & %s & & \\\\", format(uniqueN(mH$cell), big.mark = ","), uniqueN(paste(mH$comp_year, mH$comp_type))), "\\bottomrule", "\\end{tabular}")
write_tab("tab_inference.tex", L)
ir <- function(o, l, v) { r <- inf[outcome == o & label == l][[v]][1]; if (is.null(r) || is.na(r)) "--" else f2(r) }
M <- c(M, mac("NClustRound", format(uniqueN(mH$cell), big.mark = ",")), mac("NClustChamp", uniqueN(paste(mH$comp_year, mH$comp_type))))
for (o in c("persist_h", "pct_change_h", "glob_h", "improve_h", "final_later_h")) { k <- c(persist_h = "Persist", pct_change_h = "Pct", glob_h = "Glob", improve_h = "Improve", final_later_h = "Final")[o]
  M <- c(M, mac(paste0("InfRound", k, "Lo"), ir(o, "Clustered by round", "ci_lo")), mac(paste0("InfRound", k, "Hi"), ir(o, "Clustered by round", "ci_hi")),
         mac(paste0("InfChamp", k, "Lo"), ir(o, "Clustered by championship", "ci_lo")), mac(paste0("InfChamp", k, "Hi"), ir(o, "Clustered by championship", "ci_hi")),
         mac(paste0("InfHon", k), ir(o, "Honest (rule-of-thumb M)", "est")), mac(paste0("InfHon", k, "Lo"), ir(o, "Honest (rule-of-thumb M)", "ci_lo")), mac(paste0("InfHon", k, "Hi"), ir(o, "Honest (rule-of-thumb M)", "ci_hi")),
         mac(paste0("InfHonTwo", k, "Lo"), ir(o, "Honest (twice the rule-of-thumb M)", "ci_lo")), mac(paste0("InfHonTwo", k, "Hi"), ir(o, "Honest (twice the rule-of-thumb M)", "ci_hi"))) }
# number of main-table outcomes whose interval excludes zero under each alternative
for (l in inf_cols[-1]) M <- c(M, mac(paste0("InfNSig", c("Round", "Champ", "Hon", "HonTwo")[match(l, inf_cols[-1])]), inf[label == l & outcome %in% main_out, sum(ci_lo > 0 | ci_hi < 0)]))

# Appendix table: composition of the analytic sample, overall and within the primary persistence bandwidth
nearH <- mH[abs(x_pct) <= h_p]
mH[, era := fcase(comp_year <= 1991, "1983--1991", comp_year <= 1999, "1992--1999", comp_year <= 2009, "2000--2009", default = "2010--2022")]
nearH[, era := fcase(comp_year <= 1991, "1983--1991", comp_year <= 1999, "1992--1999", comp_year <= 2009, "2000--2009", default = "2010--2022")]
rnd_lab <- function(r) fcase(r == "SF", "Semifinal", r == "QF", "Quarterfinal", default = "First-round heat")
comp_rows <- list(list("Event group", "event_group", c("Sprints/hurdles", "Middle distance", "Long distance")),
                  list("Sex", "sex", c("F", "M")), list("Championship", "comp_type", c("WC", "OG")),
                  list("Round before the final", "rlab", c("Semifinal", "Quarterfinal", "First-round heat")),
                  list("Era", "era", c("1983--1991", "1992--1999", "2000--2009", "2010--2022")))
mH[, rlab := rnd_lab(round)]; nearH[, rlab := rnd_lab(round)]
vlab <- c(F = "Women", M = "Men", WC = "World Championships", OG = "Olympic Games")
pc <- function(d, v, l) formatC(100 * mean(d[[v]] == l), format = "f", digits = 1)
L <- c("\\begin{tabular}{L{4.6cm}ccc}", "\\toprule", " & Analytic sample & \\multicolumn{2}{c}{Within the bandwidth} \\\\ \\cmidrule(lr){3-4}",
       " & (all athletes) & Below cutoff & Above cutoff \\\\", "\\midrule")
for (cr_ in comp_rows) { L <- c(L, sprintf("\\multicolumn{4}{l}{\\textit{%s} (\\%%)} \\\\", cr_[[1]]))
  for (l in cr_[[3]]) if (any(mH[[cr_[[2]]]] == l)) L <- c(L, sprintf("\\quad %s & %s & %s & %s \\\\", ifelse(l %in% names(vlab), vlab[l], l), pc(mH, cr_[[2]], l), pc(nearH[x_pct < 0], cr_[[2]], l), pc(nearH[x_pct >= 0], cr_[[2]], l))) }
L <- c(L, "\\midrule", sprintf("Athletes & %s & %d & %d \\\\", format(nrow(mH), big.mark = ","), nrow(nearH[x_pct < 0]), nrow(nearH[x_pct >= 0])),
       sprintf("Rounds & %s & \\multicolumn{2}{c}{%d} \\\\", format(uniqueN(mH$cell), big.mark = ","), uniqueN(nearH$cell)),
       sprintf("Championships & %d & \\multicolumn{2}{c}{%d} \\\\", uniqueN(paste(mH$comp_year, mH$comp_type)), uniqueN(paste(nearH$comp_year, nearH$comp_type))), "\\bottomrule", "\\end{tabular}")
write_tab("tab_composition.tex", L)
M <- c(M, mac("CompNearN", nrow(nearH)), mac("CompNearRounds", uniqueN(nearH$cell)), mac("CompNearSprint", pc(nearH, "event_group", "Sprints/hurdles")),
       mac("CompNearSF", pc(nearH, "rlab", "Semifinal")), mac("CompNearRecent", formatC(100 * mean(nearH$comp_year >= 2000), format = "f", digits = 0)),
       mac("CompNearMaxRound", nearH[, .N, by = cell][, max(N)]), mac("CompNearMaxChampShare", formatC(100 * nearH[, .N, by = .(comp_year, comp_type)][, max(N)] / nrow(nearH), format = "f", digits = 0)))

# Who sets a first-heat athlete's cutoff: the other non-automatic finisher whose time is the cutoff
setter <- rd[, .(cell, aa_id, heat, n_heats, sec, appeal)]
sh <- merge(mH[, .(cell, aa_id, cutoff, x_pct)], setter[appeal == 0], by = "cell", allow.cartesian = TRUE, suffixes = c("", "_o"))[aa_id != aa_id_o & abs(sec - cutoff) < 1e-9]
sh <- sh[, .(later = as.integer(all(heat > 1)), last = as.integer(any(heat == n_heats) & all(heat > 1)), x_pct = x_pct[1]), by = .(cell, aa_id)]
M <- c(M, mac("SetterLaterPct", formatC(100 * mean(sh$later), format = "f", digits = 0)), mac("SetterLastPct", formatC(100 * mean(sh$last), format = "f", digits = 0)),
       mac("SetterLaterNearPct", formatC(100 * mean(sh[abs(x_pct) <= h_p]$later), format = "f", digits = 0)), mac("SetterN", format(nrow(sh), big.mark = ",")))
fwrite(sh, "../output/tables/cutoff_setters.csv")

# Placings in the final of marginal time qualifiers, all time qualifiers in the analytic sample, and automatic qualifiers
crF <- cr[round == "F", .(aa_id, comp_year, comp_type, sex, discipline, fplace = suppressWarnings(as.integer(place)), fsec = sec)]
crF[, `:=`(n_start = .N, n_fin = sum(!is.na(fplace))), by = .(comp_year, comp_type, sex, discipline)]
crF[, last_fin := !is.na(fplace) & fplace == max(fplace, na.rm = TRUE), by = .(comp_year, comp_type, sex, discipline)]
plc <- function(d) { x <- merge(d[, .(aa_id, comp_year, comp_type, sex, discipline)], crF, by = c("aa_id", "comp_year", "comp_type", "sex", "discipline"))
  data.table(n = nrow(x), mean_place = mean(x$fplace, na.rm = TRUE), last = mean(x$last_fin), bottom2 = mean(!is.na(x$fplace) & x$fplace >= x$n_fin - 1),
             top3 = mean(!is.na(x$fplace) & x$fplace <= 3), top8 = mean(!is.na(x$fplace) & x$fplace <= 8), dnf = mean(is.na(x$fplace)), n_start = mean(x$n_start)) }
# automatic qualifiers (place in the heat within the documented automatic places) from the same rounds, all heats
af_all <- fread("../data/clean/audit_all_finishers.csv", colClasses = list(character = "aa_id"))
autoq <- unique(af_all[cell %in% mH$cell & qual_final == "AQ" & advanced == 1, .(aa_id, comp_year, comp_type, sex, discipline)])
pl_tab <- rbindlist(list(cbind(group = "Time qualifiers within the bandwidth", plc(mH[x_pct >= 0 & x_pct <= h_p])),
                         cbind(group = "All time qualifiers (analytic sample)", plc(mH[x_pct >= 0])),
                         cbind(group = "Automatic qualifiers, same rounds", plc(autoq))))
fwrite(pl_tab, "../output/tables/final_placings.csv")
pp <- function(v) formatC(100 * v, format = "f", digits = 0)
L <- c("\\setlength{\\tabcolsep}{4pt}\\begin{tabular}{L{4.3cm}*{6}{c}}", "\\toprule", " & Athletes & Mean place & Last & Bottom two & Top three & Top eight \\\\", " & & & (\\%) & (\\%) & (\\%) & (\\%) \\\\", "\\midrule")
for (i in seq_len(nrow(pl_tab))) { r <- pl_tab[i]
  L <- c(L, sprintf("%s & %s & %s & %s & %s & %s & %s \\\\", r$group, format(r$n, big.mark = ","), formatC(r$mean_place, format = "f", digits = 1), pp(r$last), pp(r$bottom2), pp(r$top3), pp(r$top8))) }
L <- c(L, "\\bottomrule", "\\end{tabular}")
write_tab("tab_final_placings.tex", L)
M <- c(M, mac("PlaceNearMean", formatC(pl_tab[1]$mean_place, format = "f", digits = 1)), mac("PlaceNearLast", pp(pl_tab[1]$last)), mac("PlaceNearBottom", pp(pl_tab[1]$bottom2)),
       mac("PlaceNearTopThree", pp(pl_tab[1]$top3)), mac("PlaceNearTopEight", pp(pl_tab[1]$top8)), mac("PlaceAutoMean", formatC(pl_tab[3]$mean_place, format = "f", digits = 1)),
       mac("PlaceAutoLast", pp(pl_tab[3]$last)), mac("PlaceNearN", pl_tab[1]$n))

# Baseline checks, cohorts from 1991, and Romano-Wolf adjusted p-values
bc <- fread("../output/tables/baseline_checks.csv")
bv <- function(l, v = "est", fmt = f3) { r <- bc[label == l][[v]][1]; if (is.null(r) || is.na(r)) "--" else fmt(r) }
M <- c(M, mac("BasePctEx", bv("Percent change: baseline excluding the focal race")), mac("BasePctExLo", bv("Percent change: baseline excluding the focal race", "ci_lo")),
       mac("BasePctExHi", bv("Percent change: baseline excluding the focal race", "ci_hi")), mac("BasePctSt", bv("Percent change: baseline strictly before the championship")),
       mac("BasePctStLo", bv("Percent change: baseline strictly before the championship", "ci_lo")), mac("BasePctStHi", bv("Percent change: baseline strictly before the championship", "ci_hi")),
       mac("BaseImpEx", bv("Improves PB: baseline excluding the focal race")), mac("BaseImpSt", bv("Improves PB: baseline strictly before the championship")),
       mac("BaseImpExLo", bv("Improves PB: baseline excluding the focal race", "ci_lo")), mac("BaseImpExHi", bv("Improves PB: baseline excluding the focal race", "ci_hi")),
       mac("BaseImpStLo", bv("Improves PB: baseline strictly before the championship", "ci_lo")), mac("BaseImpStHi", bv("Improves PB: baseline strictly before the championship", "ci_hi")),
       mac("FocalSetsPB", bv("Focal race set the pre-championship best")), mac("FocalSetsPBLo", bv("Focal race set the pre-championship best", "ci_lo")),
       mac("FocalSetsPBHi", bv("Focal race set the pre-championship best", "ci_hi")), mac("FocalSetsPBShare", formatC(100 * mean(mH$focal_sets_pb, na.rm = TRUE), format = "f", digits = 0)))
M <- c(M, mac("JointBalChi", f2(j0$chi2)), mac("JointBalDF", j0$df), mac("JointBalP", f3(j0$p)),
       mac("JointBalAllP", f3(jb[grepl("^All", sample)]$p)), mac("JointBalNoPriorP", f3(jb[grepl("^No prior", sample)]$p)), mac("JointBalRandP", f3(jb[grepl("^One random", sample)]$p)))
for (o in c("persist_h", "pct_change_h", "glob_h", "improve_h", "final_later_h")) { k <- c(persist_h = "Persist", pct_change_h = "Pct", glob_h = "Glob", improve_h = "Improve", final_later_h = "Final")[o]
  r <- pbal[outcome == o][1]; M <- c(M, mac(paste0("PredBal", k), f3(r$est)), mac(paste0("PredBal", k, "Lo"), f3(r$ci_lo)), mac(paste0("PredBal", k, "Hi"), f3(r$ci_hi)), mac(paste0("PredBal", k, "P"), f3(r$p_rob))) }
for (o in c("persist_h", "glob_h", "improve_h", "final_later_h")) { k <- c(persist_h = "Persist", glob_h = "Glob", improve_h = "Improve", final_later_h = "Final")[o]
  M <- c(M, mac(paste0("Late", k), g(o, "Championships from 1991 on")), mac(paste0("Late", k, "Lo"), g(o, "Championships from 1991 on", "ci_lo")), mac(paste0("Late", k, "Hi"), g(o, "Championships from 1991 on", "ci_hi"))) }
M <- c(M, mac("NLate", format(est[outcome == "persist_h" & label == "Championships from 1991 on"]$N[1], big.mark = ",")))
if (file.exists("../output/tables/het_romano_wolf.csv")) { rw <- fread("../output/tables/het_romano_wolf.csv")
  M <- c(M, mac("RWMinP", f3(min(rw$p_rw))), mac("RWN", nrow(rw)), mac("RWB", rw$B[1]), mac("RWMinUnadjP", f3(min(rw$p_unadj))),
         mac("RWAgePersistP", f3(rw[contrast == "Older minus younger" & outcome == "persist_h", p_rw])),
         mac("RWAgePctP", f3(rw[contrast == "Older minus younger" & outcome == "pct_change_h", p_rw])),
         # smallest adjusted p-value among the differences shown in each table (Table 4: sex and age; appendix: earlier final)
         mac("RWMinPSexAge", f3(rw[contrast %in% c("Women minus men", "Older minus younger"), min(p_rw)])),
         mac("RWMinPExp", f3(rw[contrast == "Prior final minus first final", min(p_rw)]))) }

# Links of the 1984-92 Olympians to World Athletics identifiers (Appendix A)
oll <- fread("../data/clean/olympedia_wa_links.csv", colClasses = list(character = "wa_aa_id"))
crall <- fread("../data/clean/championship_results.csv", colClasses = list(character = "aa_id"), select = c("aa_id", "comp_year", "comp_type"))
wa_else <- unique(crall[!(comp_type == "OG" & comp_year %in% c(1984, 1988, 1992)), aa_id])
olw <- oll[match_basis == "Wikidata"]
M <- c(M, mac("NOlyAll", format(nrow(oll), big.mark = ",")), mac("NOlyWD", format(nrow(olw), big.mark = ",")),
       mac("NOlyWDElse", format(olw[wa_aa_id %in% wa_else, .N], big.mark = ",")), mac("NOlyWDOnly", format(olw[!wa_aa_id %in% wa_else, .N], big.mark = ",")),
       mac("NOlyFuzzy", oll[match_basis %in% c("dob+name", "year+name+country"), .N]), mac("NOlyHand", oll[match_basis == "hand verification", .N]),
       mac("NOlyUnlinked", oll[is.na(wa_aa_id) | wa_aa_id == "", .N]),
       mac("PostObsShare", formatC(100 * mean(mH$post_obs_h, na.rm = TRUE), format = "f", digits = 0)))

writeLines(M, "../paper/numbers.tex")
cat("tables and macros written\n")
