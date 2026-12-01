# Citations for priority-1 hand entries supplied by the author and checked against the source.
#  #2 tiebreak 19 (2005 WC W 100 m H SF): basis stays the official ranking (Kallur designated fastest loser). Measuring the
#     WA photo-finish images (1 px = 0.001 s on the linear part of each axis; every cursor reproduces the official
#     hundredths) gives Kallur 12.848 (SF1) and Krasovska 12.850 (SF2), the same order. Unofficial, so recorded as
#     corroboration only; the coded order is unchanged.
#  #3 Stepanova (2011 WC W 800 m SF1): Wikipedia (listed as Rusanova) shows her winning SF1 in 1:58.73 (Q), later
#     disqualified, so the automatic place is documented and her time is known (recorded as a recovered mark; she is an
#     automatic qualifier, so it moves no cutoff). Her heat mark (2:01.38, time qualifier) also matches the page.
#  #4 tiebreak 20 (2011 WC M 100 m SF): the official WA results PDF prints "BIB 111 (Heat 1) - 10.136" (Bailey) and
#     "BIB 1007 (Heat 1) - 10.139" (Bledman), exactly as coded.
suppressPackageStartupMessages(library(data.table)); V <- "../data/verification/"
u19 <- "https://worldathletics.org/results/world-athletics-championships/2005/10th-iaaf-world-championships-in-athletics-6937596/women/100-metres-hurdles/semi-final/result (official ranking: Kallur q); corroborated by WA photo-finish images media.aws.iaaf.org/competitiondocuments/photofinish/3365/W_100H_SF_1.jpg and W_100H_SF_2.jpg, measured Kallur 12.848 vs Krasovska 12.850 (unofficial)"
u20 <- "https://media.aws.iaaf.org/competitiondocuments/pdf/4147/AT-100-M-sf----.RS6.pdf (photo-finish reading: BIB 111 10.136, BIB 1007 10.139; cached data/raw/wa_pdfs/2011_WC_M_100m_SF.pdf)"
ust <- "https://en.wikipedia.org/wiki/2011_World_Championships_in_Athletics_–_Women's_800_metres (listed as Yuliya Rusanova: SF1 winner 1:58.73 Q; heat 1 2:01.38 q; later disqualified)"
tb <- fread(paste0(V, "hand_tiebreaks.csv"), colClasses = "character")
tb[case == "19", source_url := u19]; tb[case == "20", source_url := u20]; fwrite(tb, paste0(V, "hand_tiebreaks.csv"))
hc <- fread(paste0(V, "hand_advancement_codes.csv"), colClasses = "character")
hc[name == "Yuliya STEPANOVA" & comp_year == "2011" & round == "SF", `:=`(source_url = ust, notes = "automatic qualifier: won SF1 in 1:58.73 (Wikipedia, as Rusanova); later disqualified for doping")]
fwrite(hc, paste0(V, "hand_advancement_codes.csv"))
hm <- fread(paste0(V, "hand_recovered_marks.csv"), colClasses = "character")
hm[name == "Yuliya STEPANOVA" & comp_year == "2011" & round == "H", source_url := ust]
if (!nrow(hm[name == "Yuliya STEPANOVA" & comp_year == "2011" & round == "SF"]))
  hm <- rbind(hm, data.table(wa_id = "238403", name = "Yuliya STEPANOVA", comp_year = "2011", comp_type = "WC", sex = "F", discipline = "800", round = "SF",
                             heat = "1", mark = "1:58.73", orig_place = "1", reason = "doping (later disqualified)", source = "Wikipedia (listed as Rusanova)",
 notes = "won SF1 (Q)", decision_date = "", source_url = ust), fill = TRUE)
fwrite(hm, paste0(V, "hand_recovered_marks.csv"))
S <- fread(paste0(V, "hand_source_screen.csv"), colClasses = "character")
S[file == "hand_tiebreaks.csv" & entry == "19", `:=`(status = "source recorded", source_url = u19)]
S[file == "hand_tiebreaks.csv" & entry == "20", `:=`(status = "source recorded", source_url = u20)]
S[file == "hand_advancement_codes.csv" & entry == "Yuliya STEPANOVA" & cell == "2011_WC_F_800_SF", `:=`(status = "source recorded", source_url = ust)]
S[file == "hand_recovered_marks.csv" & entry == "Yuliya STEPANOVA" & cell == "2011_WC_F_800_H", `:=`(status = "source recorded", source_url = ust)]
# Okagbare (2021 OG W 100 m heat 6): won the heat, then provisionally suspended between the heat and the semifinal
uok <- "https://www.theguardian.com/sport/2021/jul/31/nigerias-blessing-okagbare-out-of-womens-100m-semis-after-doping-ban"
hc <- fread(paste0(V, "hand_advancement_codes.csv"), colClasses = "character")
hc[name == "Blessing OKAGBARE" & comp_year == "2021" & round == "H", source_url := uok]; fwrite(hc, paste0(V, "hand_advancement_codes.csv"))
S[file == "hand_advancement_codes.csv" & entry == "Blessing OKAGBARE" & cell == "2021_OG_F_100m_H", `:=`(status = "source recorded", source_url = uok)]
fwrite(S, paste0(V, "hand_source_screen.csv")); fwrite(S[status == "TO ADD (DL hand search)"][order(priority, cell)], paste0(V, "hand_search_list.csv"))
print(S[status == "TO ADD (DL hand search)", .N, by = substr(priority, 1, 1)])
print(S[status == "TO ADD (DL hand search)" & grepl("^1", priority), .(file, entry, cell)])
