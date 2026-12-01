# Data provenance: how the Championship Success data were built and checked

This document summarizes how the data behind *Making the Final: Persistence and Performance after a Narrow Success in Elite Athletics* (Liebowitz) were collected, harmonized, linked and validated. Every step is listed in full, with the hand-check records, in the machine-readable manifest (`docs/audit/package/data_provenance_manifest.json`, built by `code/30_build_audit_package.R`). The decisions are documented case by case in `data/verification/`.

Counts are from the final rebuild. `code/38_check_doc_numbers.R` recomputes every count in this document, in `data/verification/ADVANCEMENT_RULES.md` and in the README from the data and the paper's number macros, and reports any that disagree. The paper itself takes its numbers from those macros.

## 1. Why the data cannot simply be re-scraped

The data combine 46,005 athlete-round results from 31 championships (44,504 without Paris 2024, which enters only as outcomes) with 10,393 athlete career histories, and every scrape is rate-limited. More importantly, the coding of who advanced *on time* rests on more than 250 documented judgments, made against official sources: advancement rules, ties, annulled results and appeals. The repository includes the cleaned data and every hand-verification record, so a replicator can rerun every step from the advancement rules onward without web access (README, section 3). The raw cache is not redistributed; re-collecting it would take several days of polite scraping, and the hand-verification records would still be needed. The procedures and every hand decision are therefore documented so that they can be audited by sampling.

## 2. Sources

| Source | What it provides | Role |
|---|---|---|
| World Athletics (WA) results pages | Round-by-round results, World Championships 1983–2025 and Olympic Games 1996–2024 (no usable Q/q markers) | Primary results |
| Olympedia | Results for the 1984, 1988 and 1992 Olympics (not in WA's database); round formats, Q/q marks and overall rankings for all Olympics | Primary for 1984–1992; second source for rules and ties |
| WA Championships Statistics Handbook (Doha 2019) | Advancement rule for every World Championships round 1983–2017; original marks of athletes disqualified later; notes on protests and appeals | Most authoritative source for rules |
| Wikipedia event pages | Rule statements, Q/q/qR/qJ markers, struck-through annulled results | Third source; validation |
| WA athlete profiles | Season's bests by discipline and season, venue, scoring-table points, world-list positions | Outcomes and covariates |
| WA scoring tables (2025 edition) | Points for every time; hand-timing conversion | Scoring marks |
| WA official result PDFs and photo-finish images | Times to the thousandth | Breaking ties at the cutoff |
| LA84 Foundation digital library | Official Olympic results books (page text) | Official rankings and tiebreaks for Olympic ties; cross-check of 1984–92 times |
| Wikidata | Crosswalk between Olympedia and WA athlete identifiers | Linking 1984–1992 Olympians |
| Wikipedia list of doping cases in athletics; Athletics Integrity Unit list of ineligible persons (July 2026) | Doping sanctions | One sensitivity check only |

**Scraping policy.**
- Public pages only, one request at a time.
- Pauses of 0.8–16 seconds depending on the site, and a descriptive user agent.
- Automatic back-off when a site throttles. No header spoofing, private API keys or workarounds.
- Everything is cached, and reruns request only what is not already saved.
- Profile pages keep only research-relevant fields; contact and agent details are dropped.

## 3. Steps

**Results (A1–A5, B1).**
- 31 championships: 20 World Championships (1983–2025) and 11 Olympic Games (1984–2024). The 1984, 1988 and 1992 Games come from Olympedia, and Paris 2024 is used only for outcomes. Every round of every individual running event from 100 m to 10,000 m is included.
- The 1984–1992 Olympic results are built from Olympedia in the same format as the WA results. Near the cutoff, 15 of these rounds were cross-checked against the official reports (LA84 page text): 2 confirmed, 9 inconclusive (the page text separates names from times, or the page returned holds another round), 4 not found, none contradicted. Dropping these Games leaves the estimates null and close to the primary ones (Appendix Table B1).
- WA publishes two masters exhibition races at the 2015 World Championships (women's 400 m, men's 800 m) as a second "Final" of the event. Their 19 athletes are dropped: a finalist who did not run the event's preceding round cannot have qualified. A scan of every final found no other case.
- Each heat is ordered as it finished on the day: by time, with the published place breaking ties within the hundredth. WA's place field is sometimes the overall round rank, and it omits annulled results.

**Athlete profiles (A7).**
- Profiles were scraped politely over three days (25–27 November 2026), with the primary sample first.
- Pages that returned "not found" were saved as blank. All 80 such pages dated from the first day of scraping. When one was found to load normally, all 80 were deleted and re-requested, and every one returned full data.
- 69 profile pages return a server error, and also fail to load in a browser; 29 of them were tried once and the rest two or three times.
  - 62 have WA placeholder identifiers (01486/01487) that WA's own results pages assign.
  - Only 3 came through the Olympedia link; for those, the working profile that Wikidata records is merged in.
  - None is in the primary sample. The closest is 2.3 percent from any cutoff, and 12.4 percent in rounds before a final.
- Every primary-sample athlete has a profile with marks in the study events. One primary-sample athlete-season has a global championship appearance in the outcome window with no profile marks that season (a non-finalist outside the bandwidth), apart from the annulment cases below.
- **Indoor marks.** WA's own indoor field is never set; indoor marks carry "(i)" in the venue, and "Short Track" disciplines are indoor. Checked on the primary sample:
  - every short-track row and 99.6 percent of rows from indoor-named meetings carry the flag;
  - unflagged 60 m and December–February marks are outdoor races, mostly in the southern hemisphere.
- A few progressions list the same season's best twice, always with the same mark; 5,347 such duplicate rows are collapsed.
- The 10,464 athletes in the results include 4 unlinked 1984–92 Olympians who have no WA page, hence 10,460 profile requests.

**Linking (C1–C2).**
- The 1,901 Olympians from 1984–1992 are linked to WA identifiers through Wikidata where it records both, and otherwise by fuzzy matching on name, date of birth, sex and country; 1,897 are linked, 3 of them by hand.
- One of the hand links, Paul Osland (1988), had been fuzzy-matched to a different athlete of the same name; WA occasionally conflates athletes with the same name.
- Four athletes hold two WA profiles: Enang Mesode, Chen Wen-Xing, Sakak and Vargas. Each keeps the identifier that appears in the championship results, so later championships are attributed correctly. The second profile, recorded on Wikidata, is merged in, keeping the best mark where both list a season. Name changes were confirmed by date of birth.

**Advancement rules (D1).**
- For each of the 1,076 competition × event × round cells that lead to a later round (excluding Paris 2024 and the preliminary rounds of the sprints, which never enter the analysis), the rule ("first k in each heat plus the q fastest") comes from the most authoritative source whose rule reproduces the observed number of advancers. The order of authority is the Handbook, then Olympedia, then Wikipedia. The tolerance allows up to 4 extra advancers (appeals) and up to 2 fewer (withdrawals).
- 1,007 rules reproduce the number of advancers exactly. 62 were set or checked by hand. Restricting to exact-match rounds leaves the estimates null and close to the primary ones (Appendix Table B1).
- **Handbook links.** Of the 526 handbook-linked cells, 507 are strong links, with at least two heat winners' times matching, and 19 are weak, with one heat winner plus a rule that fits the advancers. Every weak link reproduces the advancers exactly. Of the 7 weak links that also have a Wikipedia rule, 6 agree. The exception (1997 men's steeplechase semi-finals) fits the advancers under the handbook's rule, not Wikipedia's.
- **Olympedia formats.** Of the 376 cells with an Olympedia format, 15 were checked by hand because they were flagged, and 7 of those formats were wrong. Since the cells were selected for disagreement, this is an upper bound for the unchecked cells.
- Wikipedia's Q/q colouring can be added by editors from the outcome, so it never verifies a rule on its own where it conflicts with the times.
- Only the 827 cells with time-qualifying places enter the analysis.

**Who was treated (E1–E2).**
- An athlete *advanced* if she appears in the next round.
- Advancements not earned on time are excluded from both the samples and the cutoffs. These are referee, jury or protest decisions, replacements for withdrawn qualifiers, and solo reruns.
  - Documented cases come from Wikipedia markers, hand codes or the Handbook's notes, e.g. "Cram advanced to semi-finals on protest".
  - The rest are presumed: non-automatic advancers slower than a non-advancer.
  - The split is in `output/tables/appeal_exclusions_split.csv`. Treating the presumed cases as time qualifiers leaves the estimates null and close to the primary ones (Appendix Table B1).
- The running variable is the percent margin relative to a leave-one-out cutoff, the n-th fastest time among the *other* non-automatic finishers. Athletes in a multi-way tie who are given the same level keep the same running variable.

**Ties at the cutoff (F1).** Ties at 0.01 s are ordered, in priority, by:
1. official thousandths (WA PDFs, LA84 photo-finish notes, or, for one 2009 case, measurement of the photo-finish images, labelled "measured, unofficial");
2. the official ranking (including B7: the official report marks only Tuffour q);
3. the places reported by the sources;
4. where no source distinguishes the athletes, who advanced (seven cases, none in the primary sample; dropping their rounds from the secondary sample leaves the estimates null and close to the primary ones).

The 49 hand tiebreaks are listed with their sources.

**Results annulled later (G1–G2).**
- 247 advancers had results annulled later, almost all for doping. Their result is kept as it stood on the day, with original marks recovered for 241.
- **Changed after a further review by separate AI sessions:** non-advancers whose results were later annulled for doping now also keep their original marks, because on the day their times counted toward the time qualifiers' cutoffs. Of 489 non-advancers listed as DQ (excluding Paris 2024), most are in-race infractions and keep no time. 121 are classified as anti-doping annulments, stated by a source or inferred because all the athlete's other results at the championship were also annulled. Original times are restored for 94. A safeguard in `08` reverts any restoration that would put the athlete in an automatic place she did not take up, and lists it in `data/verification/nonadv_restore_conflicts.csv`. It first caught two cases (Abeylegesse, 2009 WC 5000 m heats; Yevdokimova, 2011 WC 1500 m semi-finals). Both were Handbook marks from another championship printed under the same heading on the same Handbook page (her 2007 heat and her 2009 semi-final). `15` now keeps such an ambiguous Handbook mark only where it fits the athlete's heat, and no conflicts remain (the list is empty). In the primary sample the restoration moves the running variable of 6 time qualifiers in 3 rounds, each slightly toward the cutoff, and changes no one's treatment. Leaving these times out is a data-construction check.
- Unrecovered doping annulments among non-advancers that could move a cutoff near the primary-sample threshold were looked up on Wikipedia event pages (`37_nonadv_dq_lookups.R`). The author checked against public sources every restoration that moves a primary-sample cutoff or a first appearance, and the two former conflicts (also recorded in `37_nonadv_dq_lookups.R`). Rounds with an unrecovered doping annulment among non-advancers, other than the cases shown not to matter, join the rounds dropped by the unrecovered-mark check.
- The sources, in order, are hand entries, the Handbook, Olympedia's bracketed times, and Wikipedia's struck-through rows.
- These marks set cutoffs and places for everyone else.
- **Changed after the audit:** athletes whose own result at the championship was annulled are not observations. WA deletes annulled marks from profiles, and the annulment almost always reaches over the outcome window, so their outcomes are missing, not zero. There are 21 in the primary sample: 6 finalists and 15 non-advancers whose times are now restored. All but one (Aden, 1999 WC 1500 m) have no marks in season t+1.
- A later ban by itself is not a reason for exclusion. A sensitivity check drops every athlete ever sanctioned for doping, from outcomes only. Sanctions come from our records and two public lists, with every match near a cutoff reviewed.

**Outcomes and samples (H1, I1).**
- Seasons through 2026 are observed, so all outcome estimates use championships held through 2022.
- **Indoor marks** are kept for both persistence and performance, pooling short-track events with the matching outdoor event.
- **Points.** Every mark in the study events, indoors or out, is scored on the **official WA outdoor scoring tables** (2025 edition, parsed from the published PDF).
  - For outdoor marks this reproduces WA's own scores exactly in the middle and long distances (including the women's 3000 m back to 1983), and in 99.9 percent of sprint marks with legal or no wind; WA adds points for a headwind.
  - It also avoids WA's inconsistent scoring of indoor marks: separate short-track tables, and 0 points on oversized tracks.
  - The 1,100-point threshold is only a floor, so the outdoor conversion is applied to indoor marks too. Marks in other disciplines keep WA's score.
  - Using WA's own indoor points instead leaves the estimates null and close to the primary ones.
- **Hand-timed marks** occur in the profiles only in events from 1500 m up, where the scoring tables prescribe no conversion (+0.24 s up to 200 m and +0.14 s at 400 m would apply to sprints). Dropping them leaves the estimates null and close to the primary ones.
- **Changed after a further review by separate AI sessions:** covariate balance is tested on the analytic sample (championships through 2022), the sample that produces the estimates; the first stage and the density tests use all championships. Pre-race points differ by +21.301 points (p = 0.026), and a joint test of all eight characteristics does not reject balance (p = 0.401). Balance on all championships is reported in the appendix.

**Validation (J1).**
- A script lists every athlete, in every analysis round, whose advancement disagrees with the documented rule and the cutoff.
- Each case was resolved one at a time against official sources and logged (`hand_resolutions.csv`). The author made every hand decision without reference to athletes' later careers. Every hand file carries a source field. `hand_source_screen.csv` records which entries can affect the estimates. Every entry in a primary-sample round with an athlete inside the bandwidth now has a public source, supplied or checked by the author; each matched the logged coding. `hand_search_list.csv` lists the 24 lower-priority entries still without one.
- After resolution, **advancement and the leave-one-out rule agree for every athlete in every sample**: 0 mismatches among 18,598 athlete-rounds in the broadest sample. The primary design is therefore sharp.
- "Zero mismatches" is what remains after resolution, not an independent test. Three checks address this:
  - a blind second coding of 21 cases (below);
  - a robustness check that drops every round with a hand resolution;
  - an exact-match-rules check.
- **Transparency.** The analyses were not pre-registered, and some data-construction decisions were made after preliminary estimates had been seen. The paper says so and reports the alternatives.

## 4. Where to find each decision

| Decision | File |
|---|---|
| Advancement rules set by hand | `data/verification/hand_check_round_rules.csv` |
| Mismatch cases and their resolution | `data/verification/hand_check_advancement.csv`, `hand_resolutions.csv` |
| Tiebreaks | `data/verification/hand_tiebreaks.csv`, `tie_resolutions.csv` |
| Appeal, withdrawal and replacement codes | `data/verification/hand_advancement_codes.csv`, `hand_special_heats.csv`, `output/tables/appeal_exclusions_split.csv` |
| Annulled results and recovered marks | `data/verification/retroactive_dq_advancers.csv`, `hand_recovered_marks.csv`, `auto_recovered_marks.csv` |
| Doping sanctions (sensitivity check) | `data/clean/sanctions_list.csv`, `data/verification/hand_sanction_matches.csv` |
| Olympedia–WA links | `data/clean/olympedia_wa_links.csv`, `data/verification/hand_olympedia_links.csv`, `olympedia_link_review.csv` |
| 1984–92 cross-check | `data/verification/la84_crosscheck_1984_92.csv`, `la84_crosscheck_summary.csv` |
| Sources, dates and the hand-search list | `data/verification/hand_source_screen.csv`, `hand_search_list.csv` |
| Blind second coding | `data/verification/blind_recode_agreement.csv` |
| Detailed record of sources and decisions | `data/verification/ADVANCEMENT_RULES.md` |

## 5. Review by separate AI sessions

A separate Claude session, with access only to the manifest and the public web and none to the project files, assessed each step and spot-checked 18 decisions against the cited sources: 16 were confirmed, 2 were inconclusive, and none was contradicted. Its report is `docs/audit/AUDIT_REPORT_2026-11-27.md` (machine-readable: `audit_findings_2026-11-27.json`). It judged treatment coding at the cutoff reliable and raised six groups of recommendations. Each step's response is recorded in `docs/audit/provenance_steps.json` (`audit_response`). In summary:
- **Annulled results.** Those athletes are no longer observations. A check excludes athletes ever sanctioned.
- **Links and missing profiles.** The placeholder profiles were traced to WA's own results pages, and the duplicate-profile merging is documented.
- **Indoor and hand-timed marks.** The indoor flag was validated. The build applies the scoring tables' hand-timing conversion, which changes nothing in practice: hand-timed marks occur only from 1500 m up, where no conversion applies (section 3). There is one check with WA's indoor points and one with hand-timed marks dropped.
- **Hand verification.**
  - Decision dates and sources were added, and a blind second coding was run.
  - Handbook protest notes resolved Cram (1991) and Svoboda (2015), and corrected two hand rules (1993 men's 1500 m and steeplechase heats).
  - A place-shifting bug was fixed.
- **Rule, appeal and tie checks.** Exact-match rules, presumed appeals as time qualifiers, a 0.01 percent donut, and outcome-ordered ties in the secondary sample.
- **Housekeeping.** The documentation fixes above.

The audit-driven checks are reported together in Appendix Table B1 of the paper.

**Blind second coding.** A separate Claude session, without access to the project and blind to the logged answers, resolved a seeded random 20 of the hand resolutions plus the remaining assumption case from public sources. It agreed on the flagged athlete's status in 20 of 21 cases and on the round's rule in 19 of 21 (12 at high confidence). Both disagreements are 1990s rounds where the logged coding rests on the Statistics Handbook's protest notes, which the blind coder was not allowed to download:
- 1993 men's steeplechase heats: Davis on protest under 4+3, against the blind coder's 4+4 with Davis on time; the logged coding had itself been 4+4 until the handbook note was found;
- 1991 men's 1500 m heats: 6+6 with Cram on protest, against the blind coder's low-confidence 7+4; both agree that Roba did not advance.

Details are in `data/verification/blind_recode_agreement.csv`.
