# One-off record: hand look-ups (Wikipedia event pages) for the annulled or disqualified non-advancers that could move a
# time qualifier's cutoff in the primary sample: doping annulments with no recovered time, and unclassified cases whose
# surname is on the sanctions list, in rounds with a first-heat time qualifier within 0.8 percent of the cutoff.
# Writes verified_reason / verifier_notes into data/verification/retroactive_dq_nonadvancers.csv (kept on rebuild).
# verified_reason codes: "in-race infraction"; "no time (DNS)" / "no time (DNF)"; "slower than the round's fastest
# non-qualifier" (cannot set any cutoff); "no source gives a time" (round flagged for the unrecovered-mark check).
suppressPackageStartupMessages(library(data.table))
setwd(file.path(dirname(normalizePath(sub("--file=", "", grep("--file=", commandArgs(FALSE), value = TRUE)))), ".."))
f <- "data/verification/retroactive_dq_nonadvancers.csv"
d <- fread(f, colClasses = "character")
W <- "https://en.wikipedia.org/wiki/"
L <- rbindlist(list(
  list("2011","WC","100m","SF","CHAMBERS","in-race infraction","False start (Wikipedia event page). " ),
  list("2013","WC","3000SC","H","CHATBI","in-race infraction","R163.3, inside-border infringement (Wikipedia event page). "),
  list("2013","WC","800","SF","ROTICH","in-race infraction","R163.3(a), lane infringement (Wikipedia event page). "),
  list("2019","WC","800","SF","NABIL","in-race infraction","Rule 163.2(b) noted on Wikipedia event page (obstruction). "),
  list("2008","OG","5000","H","RAMZI","no time (DNS)","Listed DNS on Wikipedia event page. "),
  list("2015","WC","5000","H","KOROBKINA","no time (DNF)","Listed DNF on Wikipedia event page. "),
  list("2013","WC","400H","SF","KOLESNICHENKO","slower than the round's fastest non-qualifier","Wikipedia (as Davydova): 55.05; fastest non-qualifier 54.97. "),
  list("2016","OG","100m","SF","POVH","slower than the round's fastest non-qualifier","Wikipedia (as Povkh): 11.29; fastest non-qualifier 11.00. "),
  list("2022","WC","800","SF","ZAHAFI","slower than the round's fastest non-qualifier","Wikipedia: 1:46.35; fastest non-qualifier 1:45.67. "),
  list("2001","WC","400","SF","SALAHUB","no source gives a time","Wikipedia (as Solohub): DQ, no time or note. "),
  list("2013","WC","1500","SF","KARAMASHEVA","no source gives a time","Not found on the Wikipedia event page. "),
  list("2001","WC","5000","H","BAGHDAD","no source gives a time","Wikipedia: DQ, no time or note. "),
  list("2005","WC","400H","SF","GONZ","no source gives a time","Wikipedia: DSQ, no time or reason. ")))
setnames(L, c("comp_year","comp_type","discipline","round","fam","reason","note"))
for (i in seq_len(nrow(L))) {
  r <- L[i]; j <- d[, which(comp_year == r$comp_year & comp_type == r$comp_type & discipline == r$discipline & round == r$round &
                             grepl(r$fam, toupper(iconv(name, "UTF-8", "ASCII//TRANSLIT")), fixed = TRUE))]
  if (length(j) != 1) stop("no unique match: ", paste(r, collapse = " "))
  set(d, j, "verified_reason", r$reason); set(d, j, "verifier_notes", paste0(r$note, "Looked up by Claude."))
}
# Checks by the author of the restorations that move a primary-sample cutoff or a first appearance, and of the cases the
# conflict safeguard in 08 caught. Additional codes: "time confirmed"; "annulment confirmed"; "automatic place, withdrew".
A <- rbindlist(list(
  list("2012","OG","400H","SF","TITIMETS","time confirmed","Wikipedia event page: 4th in SF3 in 55.10 with no qualifier mark (fastest non-qualifier); the on-the-day DQ it notes was overturned. Olympedia: results annulled in February 2019 for an anti-doping rule violation. "),
  list("2011","WC","400","SF","YEFREMOVA","time confirmed","Wikipedia event page: 9th overall (4th in SF2) in 50.88 with no qualifier mark; the fastest non-qualifier. "),
  list("2013","WC","5000","H","GOUMRI","time confirmed","Wikipedia event page: 16th overall (7th in heat 2) in 13:31.08 with no qualifier mark; the fastest non-qualifier. "),
  list("2012","OG","100m","SF","HACKETT","annulment confirmed","Positive test at the June 2012 NCAA Championships (Trinidad Express 24 November 2012); Olympedia: results annulled from 9 June 2012 after a settlement before CAS. "),
  list("2009","WC","5000","H","ABEYLEGESSE","no time (DNS)","WA event report on the heats: non-starter after failing to finish the 10000 m final. The handbook's 15:06.26 is her 2007 heat time (same handbook page). "),
  list("2011","WC","1500","SF","YEVDOKIMOVA","slower than the round's fastest non-qualifier","Wikipedia event page: 23rd overall in SF1 in 4:11.70; fastest non-qualifier 4:08.64. The handbook's 4:04.93 is her 2009 semifinal time (same handbook page). "),
  list("2021","OG","100m","H","OKAGBARE","automatic place, withdrew","Won heat 6 in 11.05; provisionally suspended between the heat and the semifinal (The Guardian 31 July 2021). Coded Q in hand_advancement_codes.csv. ")))
setnames(A, names(L))
for (i in seq_len(nrow(A))) {
  r <- A[i]; j <- d[, which(comp_year == r$comp_year & comp_type == r$comp_type & discipline == r$discipline & round == r$round &
                             grepl(r$fam, toupper(iconv(name, "UTF-8", "ASCII//TRANSLIT")), fixed = TRUE))]
  if (length(j) != 1) stop("no unique match: ", paste(r, collapse = " "))
  set(d, j, "verified_reason", r$reason); set(d, j, "verifier_notes", paste0(r$note, "Checked by the author."))
}
fwrite(d, f); cat("updated", nrow(L) + nrow(A), "rows\n")
