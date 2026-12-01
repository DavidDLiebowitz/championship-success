# One-off correction (audit response): appeal and protest advancements documented in the WA Statistics
# Handbook (Doha 2019 edition, "Past results" pages; text in data/raw/handbooks/doha2019.txt) that the hand verification
# had coded differently. The handbook is first in the documented order of authority (ADVANCEMENT_RULES.md).
#  * 1993 WC men's 1500 m heats: handbook "First 5 & 4 fastest"; "Bile advanced to semi-finals on protest". Hand rule
#    5+5 (Bile as an ordinary time qualifier) is replaced by 5+4 with Bile qJ. (N33)
#  * 1993 WC men's 3000 m steeplechase heats: handbook "First 4 & 3 fastest to final"; "Davis advanced to final on
#    protest". Hand rule 4+4 (Davis a time qualifier) is replaced by 4+3 with Davis qJ. (N34)
#  * Already excluded as presumed appeals, now documented: Jepkosgei (2009 WC 800 m heat 1; the jury of appeal advanced
#    her after a fall), Baala (2011 WC 1500 m heat 2; "advanced to semi-finals on appeal").
#  * 2015 WC men's 110 m hurdles heat 2: "Svoboda reinstated on appeal" (previously an unclassified DQ advancer).
suppressPackageStartupMessages(library(data.table))
setwd("..")
rr <- fread("data/verification/hand_check_round_rules.csv", colClasses = "character")
rr[year == "1993" & type == "WC" & sex == "M" & disc == "1500" & round == "H",
   `:=`(verified_k = "5", verified_q = "4", verified_source = "WA Statistics Handbook (Doha 2019), past results, men's 1500m",
 verifier_notes = "First 5 & 4 fastest; Bile advanced to semi-finals on protest (corrected; was 5+5 as observed)")]
rr[year == "1993" & type == "WC" & sex == "M" & disc == "3000SC" & round == "H",
   `:=`(verified_k = "4", verified_q = "3", verified_source = "WA Statistics Handbook (Doha 2019), past results, men's 3000m steeplechase",
 verifier_notes = "First 4 & 3 fastest to final; Davis advanced to final on protest (corrected; was 4+4 as observed)")]
fwrite(rr, "data/verification/hand_check_round_rules.csv")
hc <- fread("data/verification/hand_advancement_codes.csv", colClasses = "character")
src <- "WA Statistics Handbook (Doha 2019), past results"
new <- data.table(wa_id = c("261", "3723", "171449", "56025", "183986"),
                  name = c("Abdi BILE", "Marc DAVIS", "Janeth JEPKOSGEI", "Mehdi BAALA", "Petr SVOBODA"),
                  comp_year = c("1993", "1993", "2009", "2011", "2015"), comp_type = "WC", sex = c("M", "M", "F", "M", "M"),
                  discipline = c("1500", "3000SC", "800", "1500", "110H"), round = "H", heat = c("4", "2", "1", "2", "2"),
                  mark = c("3:41.05", "8:26.49", "2:12.81", "4:13.10", "DQ"), code = "qJ", source = src,
                  notes = c("advanced to semi-finals on protest", "advanced to final on protest",
                            "jury of appeal advanced her to the semi-finals after she fell (tripped)",
                            "advanced to semi-finals on appeal after claiming he had been disadvantaged", "reinstated on appeal"),
                  orig_place = "")
hc <- rbind(hc[!(wa_id %in% new$wa_id & comp_year %in% new$comp_year & round == "H")], new)
fwrite(hc, "data/verification/hand_advancement_codes.csv")
hr <- fread("data/verification/hand_resolutions.csv", colClasses = "character")
hr[case == "N33", `:=`(cause = "Bile advanced to semi-finals on protest (WA Statistics Handbook); the documented rule 5+4 is right",
 resolution = "rule 5+4 (handbook); Bile coded qJ (protest) and excluded from the cutoff and sample (corrected; was 5+5 with Bile a time qualifier)",
                       coded_as = "hand_check_round_rules.csv; hand_advancement_codes.csv")]
hr[case == "N34", `:=`(cause = "Davis advanced to the final on protest (WA Statistics Handbook); the documented rule 4+3 is right",
 resolution = "rule 4+3 (handbook); Davis coded qJ (protest) and excluded from the cutoff and sample (corrected; was 4+4 with Davis a time qualifier)",
                       coded_as = "hand_check_round_rules.csv; hand_advancement_codes.csv")]
hr[case == "N36", `:=`(cause = "Cram advanced to semi-finals on protest (WA Statistics Handbook: 'First 6 & 6 fastest'; 'Cram advanced to semi-finals on protest')",
 resolution = "Cram coded qJ; rule 6+6 (handbook); Roba (3:42.76) is the 7th-fastest non-automatic finisher and correctly did not advance (source found; previously an ASSUMPTION)")]
add <- data.table(case = c("N38", "N39", "N40"), comp_year = c("2015", "2009", "2011"), comp_type = "WC", sex = c("M", "F", "M"),
                  discipline = c("110H", "800", "1500"), round = "H", heat = c("2", "1", "2"),
                  athlete = c("Petr SVOBODA", "Janeth JEPKOSGEI", "Mehdi BAALA"),
                  mismatch = c("DQ advancer with no recovered mark (unclassified)", "advanced while slower than non-advancers (presumed appeal)", "advanced while slower than non-advancers (presumed appeal)"),
                  cause = c("reinstated on appeal (WA Statistics Handbook)", "advanced by the jury of appeal after a fall (WA Statistics Handbook)", "advanced on appeal (WA Statistics Handbook)"),
                  resolution = c("coded qJ: an appeal advancement, excluded from the cutoff and sample; no mark needed", "coded qJ (documented)", "coded qJ (documented)"),
 coded_as = "hand_advancement_codes.csv", date = "")
hr <- rbind(hr[!case %in% add$case], add, fill = TRUE)
fwrite(hr, "data/verification/hand_resolutions.csv")
cat("rules, codes and resolutions updated\n")
