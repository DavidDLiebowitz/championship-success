# Flatten athlete profiles into (a) season-level activity panel and (b) discipline-season bests
suppressPackageStartupMessages({library(jsonlite); library(data.table); library(stringr)})
`%||%` <- function(a, b) if (is.null(a)) b else a
fs <- list.files("../data/raw/profiles", full.names = TRUE)
DISC <- c("100 Metres"="100m","200 Metres"="200","400 Metres"="400","800 Metres"="800","1500 Metres"="1500",
          "3000 Metres"="3000","5000 Metres"="5000","10,000 Metres"="10000","100 Metres Hurdles"="100H",
          "110 Metres Hurdles"="110H","400 Metres Hurdles"="400H","3000 Metres Steeplechase"="3000SC")
sb <- list(); ath <- list(); act <- list(); ch <- list()
for (f in fs){
  p <- fromJSON(f, simplifyVector = FALSE)
  if (isTRUE(p$missing)) next
  ath[[length(ath)+1]] <- data.table(aa_id = as.character(p$aaId), given = p$givenName %||% NA, family = p$familyName %||% NA,
     dob_profile = p$birthDate %||% NA, country_profile = p$countryCode %||% NA, male = isTRUE(p$male),
     n_active_years = length(p$activeYears), first_active = suppressWarnings(min(as.integer(unlist(p$activeYears)))),
     last_active = suppressWarnings(max(as.integer(unlist(p$activeYears)))))
  if (length(p$activeYears)) act[[length(act)+1]] <- data.table(aa_id = as.character(p$aaId), season = as.integer(unlist(p$activeYears)))
  for (d in p$progression){
    if (length(d$results) == 0) next
    rr <- rbindlist(lapply(d$results, function(r) data.table(season = as.integer(r$season %||% NA), mark = r$mark %||% NA,
            num = as.numeric(r$num %||% NA), date = r$date %||% NA, score = as.numeric(r$score %||% NA),
            listpos = as.numeric(r$listPos %||% NA), competition = r$competition %||% NA, venue = r$venue %||% NA)), fill = TRUE)
    rr[, `:=`(aa_id = as.character(p$aaId), discipline_name = d$discipline, indoor = isTRUE(d$indoor))]
    sb[[length(sb)+1]] <- rr
  }
  if (length(p$championships)) ch[[length(ch)+1]] <- rbindlist(lapply(p$championships, function(r)
      data.table(aa_id = as.character(p$aaId), category = r$category %||% NA, discipline_name = r$discipline %||% NA,
                 competition = r$competition %||% NA, race = r$race %||% NA, place = r$place %||% NA, date = r$date %||% NA)), fill = TRUE)
}
sb <- rbindlist(sb, fill = TRUE); ath <- rbindlist(ath, fill = TRUE); act <- rbindlist(act); ch <- rbindlist(ch, fill = TRUE)
# Athletes with two World Athletics profiles (found by linking the 1984-1992 Olympians; 23_link_olympedia_wa.js):
# the season's bests and active years of the second profile are added to the profile that appears in our
# championship data; the second profile's biographical row is dropped.
lk <- "../data/clean/olympedia_wa_links.csv"
if (file.exists(lk)) {
  L <- fread(lk, colClasses = "character")[alt_wa != "" & wa_aa_id != ""]
  dup <- L[, .(alt = unlist(strsplit(alt_wa, " "))), by = .(main = wa_aa_id)]
  z <- function(x) sub("^0+", "", x)
  dup <- dup[z(alt) != z(main)]
  remap <- function(d) { if (!nrow(d)) return(d); m <- match(z(d$aa_id), z(dup$alt)); d[!is.na(m), aa_id := dup$main[m[!is.na(m)]]]; d }
  sb <- remap(sb); act <- unique(remap(act)); ch <- remap(ch)
  ath <- ath[!z(aa_id) %in% z(dup$alt) | !z(dup$main[match(z(aa_id), z(dup$alt))]) %in% z(ath$aa_id)]
  ath <- remap(ath)
  cat("duplicate profiles merged:", sum(z(dup$alt) %in% z(sub("\\.json$", "", basename(fs)))), "of", nrow(dup), "\n")
}
sb[, discipline := DISC[discipline_name]]
sb[, sb_date := as.IDate(date, format = "%d %b %Y")]
# Indoor marks: WA's own `indoor` field is never set in the profiles; indoor performances carry "(i)" in the venue,
# and "... Short Track" disciplines are indoor by definition. (Checked on the primary sample: every short-track row and
# 99.6% of rows from indoor-named meetings carry the flag; unflagged 60 m and December-February marks are outdoor races.)
sb[, indoor_venue := grepl("(i)", venue, fixed = TRUE) | grepl("Short Track", discipline_name, fixed = TRUE)]
# Hand-timed marks end in "h" (e.g., "12.4h"); converted to electronic-equivalent times in 08_build_analysis.R
sb[, hand_timed := grepl("h$", mark)]
# A few progressions list the same athlete x season x discipline twice (a WA display duplicate). Keep one row: the best
# mark (then the higher score). This cannot change any season's best.
n0 <- nrow(sb)
setorder(sb, aa_id, season, discipline_name, num, -score)
sb <- sb[!duplicated(sb[, .(aa_id, season, discipline_name)])]
cat("duplicate season rows removed:", n0 - nrow(sb), "\n")
fwrite(sb, "../data/clean/season_bests.csv"); fwrite(ath, "../data/clean/athletes.csv")
fwrite(act, "../data/clean/active_years.csv"); fwrite(ch, "../data/clean/major_championships.csv")
cat("profiles:", nrow(ath), " SB rows:", nrow(sb), "\n")
print(sb[indoor == FALSE, .(share_listpos = mean(!is.na(listpos)), share_score = mean(!is.na(score))), by = .(decade = 10*(season %/% 10))][order(decade)])
