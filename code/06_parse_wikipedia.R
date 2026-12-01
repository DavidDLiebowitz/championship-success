# Parse Wikipedia championship event pages into athlete-by-round rows with qualification codes
suppressPackageStartupMessages({library(rvest); library(xml2); library(jsonlite); library(data.table); library(stringr)})
files <- list.files("../data/raw/wikipedia", pattern = "\\.json$", full.names = TRUE)

round_of <- function(txt){
  t <- tolower(txt)
  if (str_detect(t, "preliminar")) return("P")
  if (str_detect(t, "quarter")) return("QF")
  if (str_detect(t, "semi")) return("SF")
  if (str_detect(t, "\\bfinal\\b")) return("F")
  if (str_detect(t, "heat|round 1|first round|qualif|^round")) return("H")
  NA_character_
}
qual_code <- function(x){
  x <- str_squish(as.character(x)); x[is.na(x)] <- ""
  m <- str_match(x, "(?<![A-Za-z])(qR|qJ|QR|QJ|Q|q)(?![A-Za-z])")[, 2]
  ifelse(is.na(m), "", ifelse(m %in% c("QR", "qR"), "qR", ifelse(m %in% c("QJ", "qJ"), "qJ", m)))
}
to_sec <- function(s){
  s <- str_extract(s, "\\d+(:\\d+)*\\.\\d+|\\d+:\\d+")
  vapply(s, function(z){ if (is.na(z)) return(NA_real_); p <- as.numeric(strsplit(z, ":")[[1]]); sum(p * 60^(rev(seq_along(p)) - 1)) }, numeric(1))
}

out <- list()
for (f in files){
  meta <- str_match(basename(f), "^(\\d{4})_(WC|OG)_(M|F)_(.*)\\.json$")
  j <- fromJSON(f); doc <- read_html(j$html)
  nodes <- xml_find_all(doc, "//h2|//h3|//h4|//h5|//table[contains(@class,'wikitable')]")
  cur_round <- NA_character_; cur_heat <- NA_integer_
  for (nd in nodes){
    if (xml_name(nd) != "table"){
      txt <- str_squish(str_remove(xml_text(nd), "\\[edit\\]"))
      if (str_detect(tolower(txt), "^(summary|records|schedule|qualification|background|see also|references|external|notes|entries|preview)")) {
        if (!str_detect(tolower(txt), "heat|round")) { cur_round <- NA_character_; next } }
      hm <- str_match(txt, "(?i)(?:heat|race|group)\\s*(\\d+)")[, 2]
      r <- round_of(txt)
      if (str_detect(tolower(txt), "^(heat|race|group)\\s*\\d")) { cur_heat <- as.integer(hm) }
      else if (!is.na(r)) {
        cur_round <- r
        sm <- str_match(txt, "(?i)(?:semi-?final|quarter-?final)\\s*(\\d+)")[, 2]
        cur_heat <- if (!is.na(hm)) as.integer(hm) else if (!is.na(sm)) as.integer(sm) else NA_integer_
      }
      next
    }
    if (is.na(cur_round)) next
    tb <- tryCatch(html_table(nd, fill = TRUE), error = function(e) NULL)
    if (is.null(tb) || nrow(tb) == 0 || ncol(tb) < 3) next
    names(tb) <- make.unique(str_squish(names(tb)))
    nms <- tolower(names(tb))
    ia <- which(str_detect(nms, "athlete|name"))[1]
    inat <- which(str_detect(nms, "nation|country|noc"))[1]
    it <- which(str_detect(nms, "^time|^result|^mark"))[1]
    if (is.na(ia) || is.na(it)) next
    ih <- which(nms == "heat")[1]
    irk <- which(str_detect(nms, "^rank|^pos|^place|^#"))[1]
    inote <- which(str_detect(nms, "note|qual"))[1]
    q <- if (!is.na(inote)) qual_code(tb[[inote]]) else rep("", nrow(tb))
    q2 <- qual_code(str_extract(as.character(tb[[it]]), "[A-Za-z]+\\s*$"))
    q <- ifelse(q != "", q, q2)
    other <- setdiff(seq_along(tb), c(ia, inat, it, inote, ih, irk))
    if (length(other)) {
      q3 <- qual_code(apply(as.data.frame(tb)[, other, drop = FALSE], 1, paste, collapse = " "))
      q <- ifelse(q != "", q, q3)
    }
    dt <- data.table(year = as.integer(meta[2]), type = meta[3], sex = meta[4], discipline = meta[5],
                     wround = cur_round,
                     wheat = if (!is.na(ih)) suppressWarnings(as.integer(tb[[ih]])) else cur_heat,
                     wrank = if (!is.na(irk)) suppressWarnings(as.integer(str_extract(as.character(tb[[irk]]), "\\d+"))) else NA_integer_,
                     wname = str_squish(as.character(tb[[ia]])),
                     wnat = if (!is.na(inat)) str_squish(as.character(tb[[inat]])) else NA_character_,
                     wtime = str_squish(as.character(tb[[it]])), wqual = q)
    if (cur_round == "F") dt[, wqual := ""]
    out[[length(out) + 1]] <- dt
  }
}
wp <- rbindlist(out, fill = TRUE)
wp <- wp[!is.na(wname) & wname != "" & !str_detect(tolower(wname), "^athlete")]
wp[, wsec := to_sec(wtime)]
wp[, wnat3 := str_extract(wnat, "\\b[A-Z]{3}\\b")]
# nation is sometimes rendered as full country name only; keep name for fallback matching
fwrite(wp, "../data/clean/wikipedia_results.csv")
cat("rows:", nrow(wp), "\n")
print(wp[, .N, by = .(type, year)][order(year)])
print(wp[, .N, by = .(wround, wqual)][order(wround, wqual)])
cat("share with heat number (non-final):", wp[wround != "F", mean(!is.na(wheat))], "\n")
cat("share with 3-letter nation:", wp[, mean(!is.na(wnat3))], "\n")
