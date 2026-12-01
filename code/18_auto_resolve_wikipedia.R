# Resolve remaining advancement mismatches automatically from Wikipedia's full results rows (17_parse_wikipedia_rows.js).
# Everything written here is labelled "auto: Wikipedia ..." so it can be distinguished from the verifier's entries.
#  (1) Original marks of later-disqualified advancers (struck-through or DSQ rows) -> data/verification/auto_recovered_marks.csv
#  (2) Athletes placed in an automatic position who did not advance but whom Wikipedia marks Q (withdrew)   -> auto_advancement_codes.csv (Q)
#  (3) Non-automatic advancers whom Wikipedia marks qR/qJ (referee/jury)                                      -> auto_advancement_codes.csv (qR)
#  (4) Round rules implied by Wikipedia's Q/q marks (k = Q per heat, q = number of q) for flagged rounds, accepted only
#      if they reproduce the observed number of advancers exactly                                              -> auto_round_rules.csv
# Nothing here overrides a hand-verified entry.
suppressPackageStartupMessages(library(data.table))
setwd(file.path(dirname(normalizePath(sub("--file=", "", grep("--file=", commandArgs(FALSE), value = TRUE)))), ".."))
norm <- function(s) trimws(gsub(" +", " ", gsub("[^a-z ]", " ", tolower(iconv(s, from = "UTF-8", to = "ASCII//TRANSLIT", sub = "")))))
fam  <- function(nm) { t <- strsplit(nm, " ")[[1]]; u <- t[t == toupper(t) & grepl("[A-Z]", t)]; if (!length(u)) u <- tail(t, 1); norm(paste(u, collapse = " ")) }
hasfam <- function(f, w) { ft <- strsplit(f, " ")[[1]]; ft <- ft[nchar(ft) > 1]; wt <- strsplit(w, " ")[[1]]; length(ft) > 0 && all(ft %in% wt) }
tosec <- function(t) vapply(strsplit(t, ":"), function(z) if (length(z) == 2) 60*as.numeric(z[1]) + as.numeric(z[2]) else as.numeric(z[1]), 0)

W <- fread("data/clean/wikipedia_rows_full.csv", encoding = "UTF-8", colClasses = list(character = c("disc","heat","rank","time","qual")))
W[, wn := norm(name)]
L <- fread("data/verification/hand_check_advancement.csv", encoding = "UTF-8")
L[, c := substr(category, 1, 2)]
dq <- fread("data/verification/retroactive_dq_advancers.csv", encoding = "UTF-8", colClasses = list(character = "wa_id"))
hm <- fread("data/verification/hand_recovered_marks.csv", colClasses = "character")
hc <- fread("data/verification/hand_advancement_codes.csv", colClasses = "character")
hr <- fread("data/verification/hand_check_round_rules.csv", colClasses = "character")
af <- fread("data/clean/audit_all_finishers.csv", encoding = "UTF-8", colClasses = list(character = "wa_id"))

wmatch <- function(y_, t_, s_, d_, r_, family) {
  w <- W[W$year == y_ & W$type == t_ & W$sex == s_ & W$disc == as.character(d_) & W$round == r_]
  w[vapply(w$wn, function(z) hasfam(family, z), TRUE)]
}

## (1) unrecovered later-DQ advancers
u <- dq[recovered == FALSE & comp_year != 2024]
hm[, comp_year := as.integer(comp_year)]; u <- u[!hm, on = .(wa_id, comp_year, discipline, round)]
u[, family := vapply(name, fam, "")]
rec <- rbindlist(lapply(seq_len(nrow(u)), function(i) { x <- u[i]
  w <- wmatch(x$comp_year, x$comp_type, x$sex, x$discipline, x$round, x$family)[time != ""]
  if (nrow(w) == 0) return(NULL)
  w <- w[1]
  data.table(wa_id = x$wa_id, name = x$name, comp_year = x$comp_year, comp_type = x$comp_type, sex = x$sex, discipline = x$discipline,
             round = x$round, heat = as.character(x$heat), mark = w$time, orig_place = "", wiki_qual = w$qual,
             reason = "later disqualified (Wikipedia shows original mark)", source = paste("auto: Wikipedia row (", w$file, ")"),
             notes = paste0("Wikipedia rank '", w$rank, "', notes '", w$notes, "'"))
}))
fwrite(rec, "data/verification/auto_recovered_marks.csv")
cat("(1) original marks recovered from Wikipedia rows:", nrow(rec), "of", nrow(u), "unrecovered\n")

## (2)-(3) athlete-level marks for remaining C and B1 cases
done <- unique(hc[, .(wa_id)])
cases <- L[c %in% c("C:", "B1") & !(wa_id %in% done$wa_id)]
cases[, family := vapply(name, fam, "")]
codes <- rbindlist(lapply(seq_len(nrow(cases)), function(i) { x <- cases[i]
  w <- wmatch(x$comp_year, x$comp_type, x$sex, x$discipline, x$round, x$family)
  if (nrow(w) == 0) return(NULL); q <- w$qual[1]
  code <- if (x$c == "C:" && q == "Q") "Q" else if (x$c == "B1" && q %in% c("qR","qJ","qr")) "qR" else ""
  if (code == "") return(NULL)
  data.table(wa_id = as.character(x$wa_id), name = x$name, comp_year = as.character(x$comp_year), comp_type = x$comp_type, sex = x$sex,
             discipline = as.character(x$discipline), round = x$round, heat = as.character(x$heat), mark = x$mark_raw, code = code,
             orig_place = "", source = paste("auto: Wikipedia mark", q, "(", w$file[1], ")"),
             notes = if (code == "Q") "marked Q on Wikipedia but did not start the next round (withdrew)" else "marked qR/qJ on Wikipedia")
}))
fwrite(codes, "data/verification/auto_advancement_codes.csv")
cat("(2)-(3) athlete codes from Wikipedia marks:", if (nrow(codes)) paste(codes[, .N, by = code][, paste(code, N)], collapse = ", ") else 0, "\n")

## (4) rules implied by Wikipedia marks for rounds that still have A/B1/C cases
rounds <- unique(L[c %in% c("A:", "B1", "C:"), .(comp_year, comp_type, sex, discipline, round, n_heats)])
hr[, year := as.integer(year)]; rounds[, discipline := as.character(discipline)]; rounds <- rounds[!hr[verified_k != ""], on = .(comp_year = year, comp_type = type, sex, discipline = disc, round)]
adv <- af[, .(n_adv = sum(advanced == 1, na.rm = TRUE)), by = .(comp_year, comp_type, sex, discipline, round)]
rules <- rbindlist(lapply(seq_len(nrow(rounds)), function(i) { x <- rounds[i]
  w <- W[year == x$comp_year & type == x$comp_type & sex == x$sex & disc == as.character(x$discipline) & round == x$round]
  nQ <- w[qual == "Q", .N]; nq <- w[qual == "q", .N]; if (nQ + nq == 0) return(NULL)
  k <- round(nQ / x$n_heats); a <- adv[comp_year == x$comp_year & comp_type == x$comp_type & sex == x$sex & discipline == x$discipline & round == x$round, n_adv]
  data.table(year = x$comp_year, type = x$comp_type, sex = x$sex, disc = as.character(x$discipline), round = x$round, n_heats = x$n_heats,
             w_nQ = nQ, w_nq = nq, k = k, q = nq, n_adv = a, fits = (k * x$n_heats + nq) == a)
}))
fwrite(rules, "data/verification/auto_round_rules.csv")
cat("(4) rounds with Wikipedia marks:", nrow(rules), "; rule reproduces advancers exactly:", rules[fits == TRUE, .N], "\n")
