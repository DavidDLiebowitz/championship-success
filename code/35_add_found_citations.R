# Citations found independently by the audit and the blind second coding for hand entries
# whose source had been logged only as "verifier". Each is a public page that supports the logged decision. Writes
# source_url into the hand files and updates hand_source_screen.csv and hand_search_list.csv.
suppressPackageStartupMessages(library(data.table))
V <- "../data/verification/"
C <- data.table(
  file  = c("hand_advancement_codes.csv", "hand_advancement_codes.csv", "hand_advancement_codes.csv", "hand_recovered_marks.csv",
            "hand_recovered_marks.csv", "hand_recovered_marks.csv", "hand_recovered_marks.csv", "hand_tiebreaks.csv", "hand_tiebreaks.csv"),
  entry = c("Ali ABDOSH", "Juan Carlos HIGUERO", "Youssef BABA", "Tim MONTGOMERY", "Ibrahim Mohamed ADEN", "Natalya SHEKHODANOVA",
            "Liliya NURUTDINOVA", "DQ10", "N25"),
  cell  = c("2009_WC_M_5000_H", "2007_WC_M_1500_SF", "2007_WC_M_1500_SF", "2001_WC_M_100m_H", "1999_WC_M_1500_H", "1996_OG_F_100H_H",
            "1993_WC_F_800_H", "1996_OG_F_100H_H", "2012_OG_F_100H_H"),
 url = c("https://worldathletics.org/news/report/event-report-mens-5000m-heats (blind coding)",
            "https://en.wikipedia.org/wiki/2007_World_Championships_in_Athletics_–_Men's_1500_metres, semi-final note (blind coding)",
            "https://en.wikipedia.org/wiki/2007_World_Championships_in_Athletics_–_Men's_1500_metres, semi-final note (blind coding)",
            "https://en.wikipedia.org/wiki/2001_World_Championships_in_Athletics_–_Men's_100_metres, heat 10 (audit and blind coding)",
            "https://en.wikipedia.org/wiki/1999_World_Championships_in_Athletics_–_Men's_1500_metres, heat 3 (blind coding)",
            "LA84 Official Report 1996 v.3 p.98 (CONTENTdm pointer 35836), round 1 heat 1 (blind coding)",
            "https://en.wikipedia.org/wiki/1993_World_Championships_in_Athletics_–_Women's_800_metres, heat 3 (blind coding)",
            "LA84 Official Report 1996 v.3 p.98 (CONTENTdm pointer 35836), round 1 heat 1 (blind coding)",
            "https://en.wikipedia.org/wiki/Athletics_at_the_2012_Summer_Olympics_–_Women's_100_metres_hurdles (audit spot check)"))
key <- function(d, name_col) paste(d[[name_col]], paste(d$comp_year, d$comp_type, d$sex, d$discipline, d$round, sep = "_"))
for (f in unique(C$file)) { d <- fread(paste0(V, f), colClasses = "character"); nc <- if (f == "hand_tiebreaks.csv") "case" else "name"
  cf <- C[file == f]; i <- match(paste(cf$entry, cf$cell), key(d, nc)); stopifnot(!anyNA(i))
  d[i, source_url := cf$url]; fwrite(d, paste0(V, f)) }
S <- fread(paste0(V, "hand_source_screen.csv"), colClasses = "character")
j <- match(paste(C$file, C$entry, C$cell), paste(S$file, S$entry, S$cell)); stopifnot(!anyNA(j))
S[j, `:=`(status = "source recorded", source_url = C$url)]
fwrite(S, paste0(V, "hand_source_screen.csv"))
fwrite(S[status == "TO ADD (DL hand search)"][order(priority, cell)], paste0(V, "hand_search_list.csv"))
print(S[status == "TO ADD (DL hand search)", .N, by = substr(priority, 1, 1)])
