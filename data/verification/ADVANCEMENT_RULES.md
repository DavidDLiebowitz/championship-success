# Advancement rules and disqualified athletes: record of sources and decisions

Counts are from the final build and are checked against it by `code/38_check_doc_numbers.R`. The order in which to run the scripts is in the README.

## 1. Competition × event × round advancement rules

**Output:** `data/clean/round_rules_documented.csv`. It has one row per competition × event × round that leads to a later round.

**What each row records:**
- **Sources:** every source's rule, written as `k` automatic places per heat plus `q` time-qualifier places:
  - `hb_*`: World Athletics Championships Statistics Handbook;
  - `ol_*`: Olympedia format;
  - `olm_*`: Olympedia Q/q marks;
  - `wt_*`: Wikipedia rule sentence;
  - `wm_*`: Wikipedia Q/q marks;
  - `k_inf`, `q_inf`: the old inference from WA results.
- **Documented rule:** `k_doc`, `q_doc`, and `doc_source`.
- **Advancer check:** the number of advancers observed (`n_adv`), the number the rule implies (`expected_adv`), and the gap (`adv_gap`).
- **Flags:** any sources that were overruled, and `has_timeq`.

### Sources, in order of authority

1. **World Athletics Championships Statistics Handbook, Doha 2019 edition.**
   - **File:** `data/raw/handbooks/WC2019_Doha_Statistics_Handbook.pdf`. Downloaded from worldathletics.org: `download/downloadresultinfo?filename=80ee3ff0-ece7-439d-a0e1-f63a059a0da6.pdf&urlSlug=statistics-handbook`; 850 pages.
   - **Coverage:** every round of every World Championships from 1983 to 2017, with headings such as "First round (First 3 & 5 fastest to second round)".
   - **Parsing:** `11_parse_handbook_rules.js` crops each page into its left and right columns. Running heads can't be trusted for event or sex; for example, a men's-relay head sits over the women's 1983 100m results. So each handbook round is linked to a WA cell by its heat winners' times. It is a strong link if at least two winners match, and a weak link if one matches and the rule reproduces the number of advancers. The link is made in `14_build_round_rules.R`.
2. **Olympedia** (olympedia.org): event pages for the Olympic Games 1996–2021, cached in `data/raw/olympedia/`.
   - Each round has a "Format" statement and Q/q marks per athlete (`13_olympedia_rules.js`).
   - **Known error:** the format text for women's sprint semi-finals from 2012 says "Top 4 in each heat advanced" for three-heat rounds, which would mean 12 finalists. The Q/q marks are correct and are used instead.
3. **Wikipedia event pages:** the rule sentence in each round section, plus the Q/q markers in the results tables (`05`, `06`, `12`).

### Decision rule

The documented rule is the most authoritative source whose rule (k × heats + q) reproduces the observed number of athletes in the next round. The tolerance is **−2 to +4**:
- **Up to 4 more:** appeal reinstatements, as at Rio 2016 and in the 2023 men's 1500m.
- **Up to 2 fewer:** withdrawals.

For cells where no source meets this test, or where there is no source at all, the rule was **verified by hand**. Hand-verified rules rank above every other source and are final even if they fail the advancer test.

### Summary (excluding Paris 2024 and the preliminary rounds of the sprints; including the 1984–1992 Olympic Games)

These are the counts the paper reports (`paper/numbers_rules.tex`). The preliminary rounds held in the sprints from 2011 (15 cells) never enter the analysis and are left out.

1,076 cells, all with a rule:
- **Sources:** 512 from the handbook, 349 from Olympedia (348 format statements, 1 from Q/q marks), 153 from Wikipedia (152 rule statements, 1 from Q/q marks), and 62 verified by hand.
- **Exact match:** 1,007 rules reproduce the number of advancers exactly.
- **With time-qualifier places:** 827.
- **Place-only:** 249, of which 177 immediately precede a final.
- **Old inference wrong:** it misclassified whether a round had any time qualifiers in 62 cells.
- **One hand-verified rule fails the advancer test:** 2022 WC women's 100m hurdles heats, verified as 3+6. That implies 27 advancers, but WA shows 24 advancing from 7 heats, which would fit 3+3. This round is not in the primary sample (it is not the round before the final), but it does enter the secondary analysis.

### Historical patterns confirmed (rounds before the final)

- **Olympic sprints.** Semi-finals in the 100m, 200m, and sprint hurdles were 4+0 (two races) through 2008, and 2+2 (three races) from 2012. The 400m and 400m hurdles had 2+2 earlier in some Games (2004 and 2008 in the 400m; from 2000 in the men's 400m hurdles).
- **World Championships sprints.** The move to 2+2 semi-finals came at different times for different events: 1987–2005 for the 400m events, and about 2009–2011 for the 100m and 200m.
- **World Championships 2023 and 2025.** The 1500m (heats 6+0, semi-finals 6+0), the 5000m heats (8+0), and the steeplechase heats (5+0) were place-only. The 800m kept 2+2 semi-finals, and its heats were 3+3.
- **Women's steeplechase:** first held at the 2005 World Championships and the 2008 Olympics.

### Hand verification

`data/verification/hand_check_round_rules.csv` (142 cells) contains:
- the 62 hand-verified cells (`check` = "hand verified"), which are always kept in the file;
- every other cell where a source was overruled (78);
- every other cell with fewer advancers than its rule implies (2).

Each row lists every source's rule and text, plus `verified_k`, `verified_q`, `verified_source`, and `verifier_notes`.
- **Rules feed the build:** `14_build_round_rules.R` reads the `verified_k` and `verified_q` entries as the top-ranked source.
- **Entries are never lost:** the build keeps every entry when it rebuilds the file, and falls back on the copy in `round_rules_documented.csv` (`hv_*` columns) if the file is missing them.

**Hand-entered original marks** of later-disqualified athletes, taken from the verifier's notes, are in `data/verification/hand_recovered_marks.csv` (section 6 gives the full count). `15_recover_dq_marks.R` ranks them first. The first entered were:
- Shekhodanova, 1996 OG 100m hurdles semi-final 1: 12.67;
- Montgomery, 2001 WC 100m semi-final 2: 10.07;
- Montgomery, 2003 WC 100m semi-final 1: 10.14;
- Chambers, 2003 WC 100m semi-final 2: 10.06.

The verifier's Chouki times (2003 WC 1500m: 3:41.67 and 3:40.64) match the handbook.

## 2. Within-heat place

For some championships, notably Athens 2004, WA's `place` field is the athlete's overall rank in the round. WA's places also leave out athletes whose results were later annulled.

So `08_build_analysis.R` orders each heat as it was on the day: by time first, then by WA's place or the recovered original place, to settle photo finishes within the same hundredth of a second. Automatic qualifiers are the athletes in the first `k_doc` places by that order.

## 3. Athletes later disqualified

**Treatment is defined by what happened on the day.** An athlete who appears in the next round advanced, and is treated if she was not an automatic qualifier.

### Advanced but now listed as DQ

There are 247 such athlete-rounds outside Paris 2024 (`15_recover_dq_marks.R`; count).

**Original marks** are recovered from these sources, in this order:
0. **Hand verification** (`hand_recovered_marks.csv`).
1. **The handbook,** e.g. "Johnson DQ (r10.8) (10.24)". The rule code gives the reason: r10.x and r11.x are anti-doping; r16x and r17x are in-race infractions. A handbook page can print the same round of more than one championship under the same heading. A mark that could belong to more than one championship is kept only where it fits the athlete's heat (the printed heat number, and a time consistent with the heat's other finishers); otherwise the other sources decide. This rule rejects only the two marks described under "Conflicts" below.
2. **Olympedia,** which keeps the original time in brackets, e.g. "[9:23.06]", with a footnote giving the reason.
3. **Wikipedia.**

**Results :**
- **Recovered:** 241 of 247, from hand entries, the handbook, Olympedia and Wikipedia (including 13 recovered automatically from Wikipedia's struck-through rows).
- **Reason:** 183 cases a source or the verifier gives as anti-doping; 62 inferred to be retroactive because the athlete's later rounds at the same championship were also annulled; 2 unclassified.
- **Not recovered (5 athlete-rounds, none in the primary sample):** Nurutdinova (1993 WC 800 m SF), Young (1999 WC 400 m QF), White (2001 WC 200 m SF), Chizhenko (2007 WC 1500 m heats and SF). Stepanova (2011 WC 800 m SF) was found: Wikipedia (as Rusanova) shows her winning SF1 in 1:58.73. All were automatic qualifiers, so a missing mark cannot move a time cutoff.
- **In-race disqualifications:** one advancer, Svoboda (2015 WC 110 m hurdles heats), was reinstated on appeal (Statistics Handbook: "Svoboda reinstated on appeal"; resolved). He is coded qJ, an appeal-type advancement, and excluded; no mark is needed.

**Their original times count toward everyone else's cutoff and places.** Changed (audit response): athletes whose own result at the championship was annulled are **not estimation observations** (`annul_window = 1` in `rd_analysis.csv`). WA deletes annulled marks from profiles, and the annulment almost always reaches over the outcome window, so their outcomes are missing rather than zero. A later ban by itself is not a reason to exclude anyone.

Sensitivity checks:
- include the annulled-window athletes as observations;
- exclude athletes ever sanctioned for doping, from outcomes only (our records plus public lists; `25_build_sanctions.R`);
- leave out rounds where a mark could not be recovered (`dq_unrec`).

**Fixed:** for a later-disqualified automatic qualifier whose time is lost, everyone listed at or below her place moves down one. This shift was also being applied when the time had in fact been recovered (Cakir Alptekin, 2012 OG 1500 m SF1; Mikhou, 2017 WC 1500 m SF1), which pushed Rowbury and Mechaal to 6th and made them presumed appeals. Both are automatic qualifiers; no cutoff changed.

**List:** `data/verification/retroactive_dq_advancers.csv`, with blank `verified_mark`, `verified_reason`, and `verifier_notes` columns. Unrecovered cases come first.

### DQ and did not advance

There are 489 such athlete-rounds (excluding Paris 2024; rounds with a next round). `15_recover_dq_marks.R` runs the same recovery and classification on them as on advancers, with one more signal: an annulment is inferred when every other result of the athlete at the championship is also annulled.
- **In-race infractions** (false starts, lane infringements, obstruction): no valid time, left out of both the sample and the cutoff, as in the official results.
- **Anti-doping annulments** (121, stated or inferred): the athlete ran, and on the day the time counted toward the time qualifiers' cutoffs. Original times are restored for 94 (`08_build_analysis.R`). They set cutoffs and places but are not observations (`annul_window`).
- **Conflicts:** a restored non-advancer who would hold an automatic place she did not take up conflicts with the observed field unless a hand code records a withdrawal (Okagbare, 2021 OG 100 m heats: won heat 6, provisionally suspended before the semi-final). `08` reverts such restorations and lists them in `data/verification/nonadv_restore_conflicts.csv`. It first caught two: Abeylegesse (2009 WC 5000 m heats; she did not start, per WA's event report) and Yevdokimova (2011 WC 1500 m SF1; she ran 4:11.70). Both had been given a Handbook mark from another championship printed under the same heading on the same Handbook page (her 2007 heat time 15:06.26; her 2009 semi-final time 4:04.93). `15_recover_dq_marks.R` now keeps an ambiguous Handbook mark only in a cell where it fits the athlete's heat (printed heat number, and a time consistent with the heat's other finishers); otherwise the other sources decide. No conflicts remain, and the list is empty.
- **Look-ups:** 13 cases that could move a cutoff near the primary-sample threshold were checked on Wikipedia (`37_nonadv_dq_lookups.R`): 4 in-race infractions, 2 with no time (DNS, DNF), 3 slower than the round's fastest non-qualifier (so they cannot set a cutoff), and 4 with no source time (Salahub 2001 WC 400 m SF, Karamasheva 2013 WC 1500 m SF, Baghdad 2001 WC 5000 m heats, Luis 2005 WC 400 m hurdles SF). Rounds with an unrecovered doping annulment, other than the cases shown to be harmless, are dropped in the unrecovered-mark check (`dq_unrec`).
- **Checked by the author** (also in `37_nonadv_dq_lookups.R`): the restorations that move a primary-sample cutoff (Titimets 2012 OG 400 m hurdles SF3, Yefremova 2011 WC 400 m SF2, El Goumri 2013 WC 5000 m heats) and the annulment behind the one change in the primary sample's first appearances (Hackett 2012 OG 100 m SF1), all confirmed; the two former conflicts (Abeylegesse: did not start; Yevdokimova: 4:11.70, slower than the round's fastest non-qualifier); and Okagbare's withdrawal.
- **Effect:** in the primary sample, 6 time qualifiers in 3 rounds move slightly toward the cutoff; no treatment changes. The variant `nonadv_none` leaves these times out (Appendix Table B1).

**List:** `data/verification/retroactive_dq_nonadvancers.csv`, with `verified_mark`, `verified_reason`, and `verifier_notes` columns.

## 4. Effect on the primary sample

The primary sample is the first heat of the round before the final, in rounds with documented time-qualifier places, one observation per athlete (first appearance). From the final build:
- 2,013 athletes (2,641 athlete-rounds), of whom 1,916 competed at championships with four seasons of follow-up (1983–2022). 21 athletes whose own results were annulled (6 finalists and 15 non-advancers) are excluded as observations (they still set cutoffs); with them, 2,034 and 1,937;
- secondary sample: 1,794 athletes, all but one with a profile;
- first stage exactly 1.000 in the primary and secondary samples;
- advancement and the leave-one-out cutoff agree for every athlete in every sample: 0 mismatches among 2,666 primary athlete-rounds (including annulled athletes) and among 18,598 athlete-rounds in the broadest sample (all heats, all rounds).

## 5. Advancement mismatches (hand-check list)

`code/16_hand_check_advancement.R` writes `data/verification/hand_check_advancement.csv`. It lists every athlete, in every analysis round, whose observed advancement disagrees with the documented rule. The table below is the starting point (207 athlete-rounds). After the case-by-case resolution in section 6 and the tiebreaks in section 7, no disagreements remain; the file now holds 77 rows that document resolved cases and exclusions (20 B2 ties resolved, 1 C, 18 marked qR/qJ, 36 presumed referee/jury advancements, 2 solo reruns):

| Category | Meaning | All rounds | Primary sample |
|---|---|---|---|
| A | faster than cutoff, did not advance | 38 | 3 |
| B1 | slower than cutoff, advanced | 29 | 1 |
| B2 | equal to cutoff (tie at 0.01 s), advanced | 62 | 6 |
| C | automatic place, did not advance | 23 | 6 |
| D | advancement excluded as referee/jury decision (53) or solo rerun (2) | 55 | 8 |

Each row gives the rule, the cutoff and margin, the round's boundary (the fastest non-automatic finishers with who advanced), and the full heat order. It also has blank `verified_status`, `verified_correction`, `verified_source`, and `verifier_notes` columns, which are kept when the list is rebuilt.

In category A, 27 of the 38 cases are in rounds where a later-disqualified advancer's original time is unrecovered, so their cutoff is too slow. Solo reruns (Makwala, 2017 WC 200m; Zagré, 2022 WC 100m hurdles) are not counted as heats and are excluded like jury advancements.

## 6. Case-by-case resolution with the verifier 

The cases from section 5 were resolved one round at a time with the verifier (David Liebowitz), using:
- WA official results and start lists;
- Wikipedia event pages;
- contemporaneous WA reports.

Afterwards, a row-level re-parse of the cached Wikipedia pages (`17_parse_wikipedia_rows.js`, `18_auto_resolve_wikipedia.R`) resolved further cases automatically. Every decision is logged in `hand_resolutions.csv`, one row per case, with the cause, the resolution, the files changed, and any assumption.

| File | What it holds | Used by |
|---|---|---|
| `hand_check_round_rules.csv` (`verified_k`, `verified_q`, `verified_source`) | 62 round rules: 59 from the verifier, 3 from Wikipedia Q/q marks (source "auto: Wikipedia Q/q marks") | `14` (top-ranked source) |
| `hand_recovered_marks.csv` | 52 original times and places of later-disqualified athletes: 39 entered by hand (34 from the verifier, 5 from Wikipedia checked by hand) and 13 recovered automatically from Wikipedia | `15` (top-ranked source) |
| `hand_advancement_codes.csv` | 31 athlete codes: `qR`/`qJ` for referee, jury, or appeal advancements and replacements for withdrawn qualifiers (20); `Q` for automatic qualifiers who withdrew, or later-disqualified athletes known to have taken an automatic place whose time is lost (11; `orig_place` moves those listed below down one) | `08` |
| `hand_tiebreaks.csv` | photo-finish ties at the cutoff: times to the thousandth where known, otherwise the official order (the athlete ranked ahead is placed 0.001 s inside the cutoff) | `08` |
| `hand_special_heats.csv` | heats that are not heats of the round rule (the Rio 2016 men's 110m hurdles rain repechage, coded by WA as heat 6), treated like solo reruns | `08`, `14` |

### Patterns found

- **Wrong documented rules.** Several Olympedia format statements were wrong (for example, "3+1" for heats that were 3+3 or 2+8). Several handbook rounds were linked to the wrong cell. `14` now also rejects a handbook link whose stated destination ("to second round", "to semi-finals", "to final") differs from the round that actually followed.
- **Ties for the last automatic place.** When two athletes tie for the last automatic place, both qualify automatically and one time place is lost. Examples: 2011 women's 100m hurdles heats; 2011 men's 110m hurdles heats (assumed, not officially confirmed); 1991 men's 200m heats. These rounds are coded with the effective number of time places.
- **Withdrawals and replacements.** Some automatic qualifiers withdrew before the next round, and in some cases the next-fastest loser was added in their place (Zhoya/Izumiya and Fischer-Breiholz/Delgado, 2025 World Championships, per WA start lists). Withdrawn athletes are coded `Q`; replacements are excluded like `qR`.
- **Name changes.** WA lists some later-disqualified athletes under later names: Kolesnichenko is Davydova, Stepanova is Rusanova, Sharmina is Martynova. Identities were confirmed by date of birth.
- **Assumptions.** Each is flagged in `hand_resolutions.csv`:
  - 2011 men's 110m hurdles heats: tie to 0.001 s not confirmed.
 - (Resolved) 1991 men's 1500m heats: the Statistics Handbook gives "First 6 & 6 fastest" and "Cram advanced to semi-finals on protest", so 6+6 with Cram qJ is documented. Roba (3:42.76) is the 7th-fastest non-automatic finisher. Wikipedia's colouring of Cram as a seventh q is an editor's reading of the outcome.
- **Handbook protest notes (audit response).** Scanning the handbook's "advanced … on protest/appeal" notes found two hand rules that had been fitted to the outcome:
  - 1993 WC men's 1500 m heats: 5+4 (handbook) with Bile on protest, not 5+5 with Bile as a time qualifier;
  - 1993 WC men's 3000 m steeplechase heats: 4+3 with Davis on protest, not 4+4. This round is in the primary sample; one first-heat non-finalist (Buckner) moves from −0.15 to −0.39 percent.

  The notes also documented four presumed appeals: Jepkosgei 2009 W 800 m, Baala 2011 M 1500 m, Rowbury 2009 W 1500 m (by the Referee), and Cram 1991.

### Status after the rebuild

- **Primary sample:** every remaining advancement mismatch is resolved, and the first stage is exact. Advancement and the documented rule agree for every athlete.
- **Open:** 5 later-disqualified advancers whose original mark no source has, all automatic qualifiers outside the primary sample (listed in section 3), and the 4 non-advancers with no source time (section 3).
- **Ties:** all ties at the cutoff are resolved (section 7); every sample has 0 mismatches.

## 7. Ties at the qualifying cutoff (added)

User rule: athletes with the same time (to 0.01 s) who are reported in the **same place** are true ties and stay exactly at the cutoff. Athletes with the same time reported in **different places** are ordered by those places, which are taken as correct. `code/20_resolve_ties.R` applies this using WA, Wikipedia (row-level parse) and Olympedia (`code/19_parse_olympedia_rows.js`, `data/clean/olympedia_rows.csv`) and writes `tie_resolutions.csv`. `08` then puts athletes placed behind 0.001 s per level outside the cutoff.

- **Same heat:** the place in the heat decides.
- **Different heats:** the round's overall ranking decides (Olympedia's overall table for the Olympics, otherwise Wikipedia's ranked summary table). Where no source ranks the round overall, the official outcome decides: an athlete who advanced on time is taken to be ahead of one who did not.
- **All tied athletes advanced:** they shared the last places under the tie rule, so they are a true tie.
- **Hand tiebreaks** (`hand_tiebreaks.csv`) override everything.
- **Conflicts** (the reported places would put a non-advancer ahead of an advancer) were resolved by official thousandths: 2008 OG men's 100m heats (Beijing Official Results, LA84: Unger 10.453, Emedolu and Wibowo 10.456; Olympedia's order was wrong) and 2015 WC men's 400m hurdles heats (WA photo-finish note: Koech 49.371, Bultheel 49.372, Ukaoma 49.380).
- **Where no source distinguishes the tied athletes** (B3, B6, B7, D2–D5), the verifier ordered them by who advanced; these rows are marked "assumed from outcome" in `hand_tiebreaks.csv`. One 2009 case (B2) uses thousandths measured from the WA photo-finish images.
- **Run order:** 08, then 20, then 08. 20 reads the untied times and cutoffs (`sec_untied`, `cutoff_untied`) from the audit file.

**Ties for the last automatic place**, applied automatically in `08` to rounds that are not hand-verified: each extra automatic qualifier costs one time place, but only when the observed time qualifiers confirm a place was lost (`output/tables/auto_place_ties.csv`). This applied to 2023 WC men's 100m heats (3+3 became 3+2). It did not apply to 1999 WC men's 100m heats or 2003 WC women's 100m hurdles semi-finals, where the published number of time qualifiers still advanced.

**Thousandths from WA official result PDFs** (`code/21_fetch_wa_result_pdfs.js`, saved to `data/raw/wa_pdfs/`). WA's official PDFs print times to the thousandth next to the hundredth, e.g. "13.12 (.113)"; WA rounds up, so "11.00 (.993)" means 10.993. The PDFs are fetched from WA's media server (`media.aws.iaaf.org/competitiondocuments/pdf/<folder>/AT-<event>-<M|W>-<round>----.RS<n>.pdf`). The folder is the competition id from 2021 on, and 6033 for Doha 2019. Folders for earlier championships differ from competition ids and were found from links on WA's results pages : 2007 3653, 2009 3658, 2011 4147, 2013 4873, 2015 4875, 2017 5151 (stored in `21_fetch_wa_result_pdfs.js`). PDFs before 2011 print no thousandths. Recorded in `hand_tiebreaks.csv` with source "WA official results PDF": 2019 WC men's 100m heats and semi-finals, 2019 men's 110m hurdles heats, 2021 OG women's 100m semi-finals, 2021 men's 110m hurdles heats, 2022 WC women's 100m hurdles heats, 2022 men's 100m heats, 2022 men's 110m hurdles heats. Verifier-supplied thousandths: 2021 OG men's 200m heats, 2023 WC women's 100m heats, 2025 WC women's 100m hurdles heats, 2025 men's 110m hurdles semi-finals, 2025 men's 200m heats. Notes fields in the hand files must not contain commas.

## 8. Exhibition races published as finals (added)

World Athletics lists masters exhibition races at the 2015 World Championships (women's 400 m, 9 athletes; men's 800 m, 10 athletes) as a second "Final" of the event, and the parser merged them into the real finals. `08_build_analysis.R` drops any finalist who did not run the event's preceding round (`output/tables/exhibition_finalists_excluded.csv`). A scan of every final found no other cases. One of these masters athletes shares a name with the 1988 Olympian Paul Osland, to whom he had been linked by fuzzy matching. The Olympian is now hand-linked to his own profile (WA 14173688; `hand_olympedia_links.csv`).
