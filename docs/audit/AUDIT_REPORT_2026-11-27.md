# Independent audit of the data-construction pipeline

*Championship Success: regression discontinuity at the last time-qualifying place. Audit date 2026-11-27. Inputs: `data_provenance_manifest.json` and the public web only. About 60 minutes; 23 web requests (9 to worldathletics.org, 3 to the WA media server, 7 to the Wikipedia API, 2 to the LA84 API, 1 to Wikidata, 1 to Olympedia). No site refused a request. The machine-readable version is in `audit_findings.json`.*

## Overall verdict

The pipeline is broadly sound, and better documented than most hand-built sports datasets. The order of authority among sources is sensible (handbook > Olympedia > Wikipedia for rules; official thousandths > official ranking > reported places > outcome for ties). The leave-one-out running variable is the right construction, and restoring annulled marks so that cutoffs reflect the race as run is well executed. Every tiebreak, round rule, recovered mark and link I checked against a public source matched it: 16 of 18 checks were confirmed, 2 were inconclusive, and none was contradicted. **Treatment coding at the cutoff looks reliable for the primary sample.** The main risks lie on the outcome side, and in a few documentation gaps:

1. Athletes later sanctioned for doping are kept as *estimation observations*, although bans and annulled marks truncate their outcomes in a way plausibly correlated with treatment.
2. The linking order in C1 sends some 1984–1992 Olympians to broken WA placeholder profiles when Wikidata gives a working one. This produces most of the 69 "unretrievable" profiles.
3. Scoring indoor marks on the outdoor tables can move athlete-seasons across the 1,100-point floor, and the scoring checkpoints are incomplete.
4. One person did all the hand verification, under a single date and often with uncited "verifier" sources, and a few resolutions fit the rule to the observed outcome.

None of these is a clear error that would overturn treatment coding. Each should get a targeted fix or a sensitivity check before publication.

## Step-by-step assessment

| Step | Verdict | Main concern | Recommended action |
|---|---|---|---|
| A1 Competition IDs | Appropriate (low) | Says "Olympics 1996–2024", but the 31 championships include 1984–92 from Olympedia | Fix the wording |
| A2 WA results | With caveats (low) | Base page embeds only day-1 events; the per-event parameters are undocumented. WA's `qualified` flag is empty (0 of 86 results), so it supplies no Q/q markers | Document the request parameters; say that WA has no Q/q flags |
| A3 Wikipedia | With caveats (low) | Q/q colouring is often editor-derived from outcomes (e.g., Cram 1991 coloured q), so auto-verifying rules from it is partly circular | Do not let Wikipedia markers alone verify a rule that conflicts with the times |
| A4 Olympedia | With caveats (low) | Format text wrong in at least 6 hand-overruled cells | Report the contradiction rate among the 352 accepted Olympedia-format cells |
| A5 1984–92 OG | With caveats (low) | Secondary source. Linking and profile problems concentrate in these Games | Sensitivity check dropping 1984–92; LA84 cross-check of times at the cutoff |
| A6 Handbook | With caveats (**medium**) | At least 7 documented handbook mislinks (e.g., 2003 M 1500 "2+8", 2013 M 100 "3+5", 2017 W 1500), each caught only by J1. The weak-link rule is permissive | Report the strong/weak split; hand-check a sample of weak links that produced no mismatch |
| A7 Profiles | **Concern (medium)** | 61 of 69 errors are 01486/01487 placeholder IDs. The Wikidata alternative loads (Enang Mesode). 29 errors were tried only once. Parsable-but-empty pages may pass as valid profiles. Duplicate season rows. Counts don't add up: 10,460 to profile vs 10,395 saved + 69 errors = 10,464 | Re-link to Wikidata IDs and re-scrape; audit zero-mark profiles against later championship appearances; reconcile the counts |
| A8 PDFs / photo finish | With caveats (low) | B2's 0.003 s gap is about 4 px on re-saved JPEGs with different scales and operator-placed cursors. Reproducing the hundredths validates only to ±0.005 s | Label B2 "measured, unofficial"; include it in the tie sensitivity check |
| A9 LA84 | Appropriate (none) | — | Record the CONTENTdm pointer for each cited page |
| B1 Parsing / exhibition | With caveats (low) | The rule "finalists who did not run the preceding round" depends on athlete IDs. It would drop a real finalist whose ID changes between rounds (duplicate profiles or name changes, C2) | Identify exhibition races by race label; keep the rule as a check |
| C1 Olympedia–WA links | **Concern (medium)** | The Osland fix was not generalized: 4 more flagged duplicates (Enang Mesode, Chen Wen-Xing, Sakak, Vargas) keep fuzzy links to placeholders, against Wikidata | Resolve by hand; give Wikidata precedence when the fuzzy target is a placeholder or fails to load |
| C2 Duplicates / names | With caveats (low) | Too thin to reproduce (no count, no merge rule) | List the merged profiles and the merge rule |
| D1 Round rules | With caveats (**medium**) | The +4/−2 tolerance accepted wrong rules at least 5 times (e.g., 2012 W 100 3+1, 2021 M 800 3+3). It works only because J1 catches the resulting mismatches | Sensitivity check on the 1,024 exact-match cells; require a second source when the match is not exact |
| E1 Appeal advancements | With caveats (**medium**) | The presumption conditions on the outcome and depends on correct automatic places, which annulled results distort. The 56 exclusions are not split into documented vs presumed | Report the split; fuzzy-RD sensitivity keeping presumed cases as treated |
| E2 Running variable | Appropriate (low) | Partial orderings in three-way ties need stating | Document x for multi-way ties |
| F1 Ties | With caveats (low) | Ordering by outcome is defensible as a last resort and cannot mechanically bias Y. It forces a sharp design at x ≈ 0, where the kernel weight is highest. The seven cases appear to fall in secondary-sample rounds. B7 is mislabelled (the official report's q mark is documentary evidence) | Donut sensitivity check (drop \|x\| < 0.01%) and a check dropping the 7 pairs plus B2 |
| G1 Annulled results | **Concern (high)** | Using original marks for cutoffs and places is correct. Keeping sanctioned athletes as *observations* is not: bans and WA annulments truncate their outcomes, and retesting concentrates on finalists, so the bias plausibly correlates with treatment. Svoboda 2015 is "unclassified". Many marks are sourced only to "verifier" | Exclude sanctioned athletes as observations (keep their marks for cutoffs), in the main specification or alongside it; resolve Svoboda and the 7 unrecovered marks; cite sources |
| H1 Outcomes / scoring | **Concern (medium)** | Outdoor-table scoring of indoor marks moves seasons across 1,100 (McCormack 2013: 4:13.96i = 1116 on WA, below 1,100 outdoors). The text says "best outdoor mark", contradicting A7. 78 of 84 checkpoints present (no men's 100 m; no 1,100 row for women's 100 m or men's 110 m H). Hand-timed marks are scored as electronic. Pre-race covariates are defined correctly | Sensitivity checks with outdoor-only marks and with WA short-track points; complete the checkpoints; flag hand times |
| I1 Samples | With caveats (low) | Design checks include Paris 2024, which estimation excludes | Run design checks on the estimation universe |
| J1 Hand verification | **Concern (medium)** | Zero mismatches is the residual after resolution, not an independent validation. Single coder; all 75 entries dated 2026-11-25; many uncited. N30, N31, N35 and N36 fit the rule to the outcome (for N36, Wikipedia shows Cram as a 7th q, and no source is cited for the appeal). Key decisions are dated at the end of the build (2026-11-27) | Second-coder re-resolution of 20 random cases plus all ASSUMPTION cases; a source and date per entry; state whether the late decisions preceded any look at estimates |

## Judgment calls the brief asked about (summary)

- **F1, outcome-ordered ties.** Defensible. The ordering uses only treatment, never Y, so it cannot bias later-career outcomes mechanically. For B3 and D5, Wikipedia offers no thousandths or ranking beyond the q colouring, so no public source distinguishes the athletes. Impact is small (7 pairs) and appears confined to secondary samples. Still report a donut check.
- **G1, annulled results.** Right for the cutoff, wrong (or at least not the safest choice) for the observation set. See the table.
- **A8, measured thousandths.** Plausible but at the resolution limit; treat B2 as a tie in sensitivity checks.
- **D1, tolerance.** Loose, but self-correcting through J1; show the exact-match results.
- **E1, presumed appeals.** Standard where documented; quantify the presumed share.
- **C1, linking.** The order is good; apply the Osland fix to the four other flagged duplicates.
- **A7, blank profiles.** Re-requesting the 80 day-1 profiles was correct. Leaving the 69 missing is adequate only if the "not in the primary sample" claim is shown and the placeholder links are fixed. Most of them can probably be recovered through Wikidata.
- **J1, single verifier.** The log is good enough for a third party to follow, but not to reproduce: add sources and a second coder.
- **A7/H1, indoor marks.** Outdoor-table scoring is conservative in level but not neutral at the threshold, and indoor racing may differ by finalist status. Report both alternatives.
- **B1, exhibition races.** Correct for 2015; define exhibition races by race label.
- **H1, pre-race covariates.** Excluding the race is the right definition; it keeps the running variable out of the balance covariates.

## Spot checks

| # | Step | Record | Source requested | Expected → found | Result |
|---|---|---|---|---|---|
| 1 | A1 | Aug 2013 window | WA calendar page | Moscow listed → id 7003368, iaafId 4873 | Confirmed |
| 2 | A2 | Moscow M 100 m R1 (A4, N20) | WA results 7003368 | Results present → day-1 events only; times fit 3+3; no Q/q flags | Confirmed |
| 3 | F1/A8 | A3, 2015 M 400 m H | WA PDF 4875 RS4 | 0.371/0.372/0.380 → exactly as recorded | Confirmed |
| 4 | F1/A9 | B4, 2004 M 400 m H | LA84 API, p.169 | Ranks 23 vs 24 → Tesarik 23 (q), El Idrissi 24 | Confirmed |
| 5 | F1 | B3, 2007 M 400 m (outcome-ordered) | Wikipedia | Nothing distinguishes them → all =23, 45.44 | Confirmed |
| 6 | F1 | D5, 1991 M 400 m H (outcome-ordered) | Wikipedia | Nothing distinguishes them → all 49.77, no ranking | Confirmed |
| 7 | A8 | B2, 2009 W 100 m heats 3–4 | WA photo-finish JPEGs | 0.003 s readable → gap ≈ 4 px; validation too coarse | Inconclusive |
| 8 | D1 | 2016 W 100 m heats 2+8 | Wikipedia | 2+8 → confirmed; Bingham 11.41 and Baptiste 11.42 out | Confirmed |
| 9 | D1 | 2021 M 400 m H heats 4+4 | Wikipedia | 4+4 → confirmed; Smidt Q, Müller q | Confirmed |
| 10 | D1/A4 | 1996 W 100 m H heats 4+8; DQ10 | Olympedia 65115 | 4+8 and [13.24] → confirmed; 6th/7th order not shown | Confirmed |
| 11 | D1/J1 | 1991 M 1500 m heats (N36) | Wikipedia | Support for an appeal → Cram coloured as a 7th q; no appeal mentioned | Inconclusive |
| 12 | G1 | Montgomery 2001 (9.92, 10.07) | Wikipedia | Struck marks → both confirmed | Confirmed |
| 13 | G1 | 2012 W 100 m H Yanit/Galitskaya/Kondakova | Wikipedia | 12.70/12.89/13.10 → confirmed | Confirmed |
| 14 | C1 | 8 Olympedia IDs | Wikidata SPARQL | Same WA IDs → 3 confirmed; 4 flagged duplicates differ from the data | Confirmed |
| 15 | A7 | Kenteris profile | WA | Loads; (i) only in venue → yes; duplicate 1997 row | Confirmed |
| 16 | A7/H1 | McCormack profile | WA | Loads; points fit checkpoints → yes; 2013 indoor 1500 m crosses 1,100 | Confirmed |
| 17 | A7 | Xu Zhouzheng profile | WA | Loads → yes; duplicate 2011 row | Confirmed |
| 18 | A7/C1 | Enang Mesode (open error) | WA | Still missing → 302 then HTTP 500; Wikidata ID 14550131 loads | Confirmed |

Not checked, to stay within the time and request budget: the WA scoring-table PDF (checked indirectly against profile scores) and the WA Statistics Handbook (excluded by the brief).

## Ranked recommendations

1. **G1:** Keep sanctioned athletes' original marks for cutoffs and places, but exclude them as estimation observations (main specification, or reported alongside it). Replace the "drop the round" sensitivity check with this.
2. **C1/A7:** Re-link the flagged duplicates and every placeholder (01486/01487) profile to Wikidata's WA identifier and re-scrape. Then show directly that no remaining missing profile is in the primary sample. Audit saved profiles with zero study-event marks.
3. **H1:** Report outcomes using outdoor-only marks and using WA's short-track points. Fix the "best outdoor mark" wording, complete the scoring checkpoints, and flag hand-timed marks.
4. **J1:** Have a second coder independently re-resolve a random 20 cases plus all ASSUMPTION cases (N30, N31, N35, N36). Give every hand entry a source and a date. State whether the 2026-11-27 decisions preceded any look at estimates.
5. **D1/E1/F1:** Run sensitivity checks on exact-match rule cells only, with presumed appeal advancers kept as treated (fuzzy RD), and with a donut (|x| < 0.01 percent) dropping the 7 outcome-ordered ties and B2.
6. **Housekeeping:** Reconcile 10,460 vs 10,464; document A2's request parameters, the C2 merge rule and the Svoboda 2015 record; relabel B7.
