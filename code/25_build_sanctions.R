# Doping sanctions from two public lists, matched to the athletes in our championship data.
# Used only for the robustness check that drops athletes ever sanctioned for doping from the OUTCOME observations
# (they always keep their place in the treatment definition: their marks still set cutoffs and places).
# Inputs (data/raw/sanctions/, retrieved/28 with a plain user agent):
#   wikipedia_doping_athletics.json  Wikipedia "List of doping cases in athletics" (wikitext via the MediaWiki API)
#   aiu_global_list_2026-06.pdf/.txt Athletics Integrity Unit "Global List of Ineligible Persons", uploaded 01/07/2026
#                                    (text extracted with xpdf `pdftotext -table`)
# Output: data/clean/sanctions_list.csv (one row per listed sanction) and
#         data/verification/sanction_matches_candidates.csv (name + country matches to our athletes, for hand checks).
#         Hand decisions: data/verification/hand_sanction_matches.csv (aa_id, source_name, decision, notes).
suppressPackageStartupMessages({library(data.table); library(jsonlite); library(stringi)})
norm <- function(s) { s <- stri_trans_general(s, "Latin-ASCII"); s <- tolower(gsub("[^A-Za-z ]+", " ", s)); trimws(gsub(" +", " ", s)) }
key <- function(s) vapply(strsplit(norm(s), " "), function(t) paste(sort(t[nchar(t) > 1]), collapse = " "), "")

## Wikipedia
w <- fromJSON("../data/raw/sanctions/wikipedia_doping_athletics.json")$parse$wikitext$`*`
rows <- strsplit(w, "\n\\|-")[[1]][-1]
wp <- rbindlist(lapply(rows, function(r) {
  cells <- trimws(sub("^\\|", "", grep("^\\|", strsplit(r, "\n")[[1]], value = TRUE)))
  if (length(cells) < 4) return(NULL)
  nm <- sub(".*\\[\\[(?:[^]|]*\\|)?([^]]+)\\]\\].*", "\\1", cells[1], perl = TRUE)
  nm <- gsub("<!--.*?-->|\\{\\{[^}]*\\}\\}|<[^>]+>", "", nm)
  cty <- toupper(sub(".*\\{\\{(?:flagathlete\\|[^|]*\\|)?([A-Za-z]{3})\\}\\}.*", "\\1", cells[2], perl = TRUE))
  data.table(source = "Wikipedia", name = trimws(nm), country = if (nchar(cty) == 3) cty else NA_character_, dob = NA_character_,
             event = gsub("\\[\\[(?:[^]|]*\\|)?([^]]+)\\]\\]", "\\1", cells[3], perl = TRUE),
             violation = gsub("<[^>]+>|\\[\\[|\\]\\]", "", cells[4]))
}), fill = TRUE)
wp <- wp[nchar(name) > 2]

## Athletics Integrity Unit
a <- iconv(readLines("../data/raw/sanctions/aiu_global_list_2026-06.txt", warn = FALSE), "latin1", "UTF-8")
a <- a[grepl("  athlete  ", a)]
aiu <- rbindlist(lapply(a, function(l) {
  f <- strsplit(trimws(l), "  +")[[1]]
  dates <- regmatches(l, gregexpr("[0-9]{2}/[0-9]{2}/[0-9]{4}", l))[[1]]
  nat <- f[grepl("^[A-Z]{3}$", f)][1]
  data.table(source = "AIU", name = f[1], country = nat,
             dob = if (grepl("^[0-9]{2}/[0-9]{2}/[0-9]{4}$", f[2])) f[2] else NA_character_,
             event = paste(f[grepl("Sprint|Distance|Hurdle|Throw|Jump|Walk|Combined|Discus|Hammer|Shot|Javelin|ASP", f)], collapse = "; "),
             violation = if (length(dates) >= 2 || (length(dates) == 1 && !grepl("^[0-9]{2}/[0-9]{2}/[0-9]{4}$", f[2]))) dates[min(length(dates), if (grepl("^[0-9]{2}/", f[2])) 2 else 1)] else NA_character_)
}), fill = TRUE)
# AIU names are "FAMILY, Given"
aiu[, name := trimws(ifelse(grepl(",", name), paste(sub("^[^,]*, *", "", name), sub(",.*$", "", name)), name))]

S <- rbind(wp, aiu, fill = TRUE)
S[, nkey := key(name)]
fwrite(S, "../data/clean/sanctions_list.csv")
cat("sanctions listed: Wikipedia", nrow(wp), "| AIU", nrow(aiu), "\n")

## Candidate matches to the athletes in our championship results: same sorted name tokens and the same country
cr <- fread("../data/clean/championship_results.csv", colClasses = list(character = c("aa_id", "wa_id")))
A <- unique(cr[, .(aa_id, name, country, dob)])[, .SD[1], by = aa_id]
A[, nkey := key(name)]
m <- merge(A, S[, .(nkey, s_name = name, s_country = country, s_dob = dob, s_event = event, s_violation = violation, source)],
           by = "nkey", allow.cartesian = TRUE)
m[, country_ok := is.na(s_country) | s_country == country]
m[, dob_ok := fifelse(is.na(s_dob) | is.na(dob) | dob == "", NA, gsub("/", "-", s_dob) == dob)]
m <- m[country_ok == TRUE & !(dob_ok %in% FALSE)]
fwrite(m[, .(aa_id, name, country, dob, source, s_name, s_country, s_dob, s_event, s_violation)],
       "../data/verification/sanction_matches_candidates.csv")
cat("candidate matches (name + country, DOB not contradicted):", nrow(m), "athletes:", uniqueN(m$aa_id), "\n")

## Hand-check log. Every candidate is listed. Matches for athletes within 1% of a cutoff in the primary or secondary
## samples were reviewed one by one (name, country, event group and dates all consistent, Claude, for the
## author to confirm); the others are accepted on name + country with no contradicting birth date. To reject a match,
## set decision = "reject" in data/verification/hand_sanction_matches.csv (kept on rebuild).
hf <- "../data/verification/hand_sanction_matches.csv"
old <- if (file.exists(hf)) fread(hf, colClasses = "character") else data.table(aa_id = character(), s_name = character(), source = character(), decision = character(), notes = character())
new <- unique(m[, .(aa_id, name, country, source, s_name, s_country, s_event, s_violation)])
new <- merge(new, old[, .(aa_id, s_name, source, decision, notes)], by = c("aa_id", "s_name", "source"), all.x = TRUE)
new[is.na(decision), `:=`(decision = "accept", notes = "name + country match; birth date not contradicted")]
fwrite(new, hf)
cat("hand_sanction_matches:", nrow(new), "rows;", new[decision == "accept", uniqueN(aa_id)], "athletes accepted\n")
