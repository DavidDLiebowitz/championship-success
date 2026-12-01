// One-off update of docs/audit/provenance_steps.json after the independent audit of (audit response).
// Every change answers a finding in docs/audit/AUDIT_REPORT_2026-11-27.md; "audit_response" records what was done.
const fs = require("fs");
const F = "../docs/audit/provenance_steps.json";
const p = JSON.parse(fs.readFileSync(F, "utf8"));
const S = id => p.steps.find(s => s.id === id);
const resp = (id, txt) => { const s = S(id); s.audit_response = (s.audit_response || []).concat(txt); };
const set = (id, k, v) => { S(id)[k] = v; };
p.notes = (p.notes || "") + " Updated in response to the independent audit of (docs/audit/AUDIT_REPORT_2026-11-27.md); each step's audit_response lists the changes.";

set("A1", "what", "List every World Athletics Championships (1983-2025) and Olympic Games (1984-2024) and find each one's World Athletics (WA) competition identifier: 31 championships = 20 World Championships + 11 Olympic Games, of which the 1984, 1988 and 1992 Games come from Olympedia (A5) and Paris 2024 is used for outcomes only.");
resp("A1", "Wording corrected (the step said Olympics 1996-2024).");
resp("A2", ["WA's results page data carry no usable Q/q qualification flags (the `qualified` field is empty), so every Q/q marker comes from Olympedia, Wikipedia, hand codes or the Statistics Handbook's notes (E1 depends on this).",
            "Request pattern: one results page per competition x event x round, addressed by competition identifier, event and day; each response is cached in data/raw/championships/ and never re-requested (code/02_scrape_championships.js)."]);
resp("A3", "Principle stated: Wikipedia's Q/q colouring can be added by editors from the outcome, so it never verifies a rule on its own where it conflicts with the times (example: Cram, 1991 WC men's 1500 m heats, coloured as a seventh q; the handbook records a protest advancement).");
resp("A4", "Contradiction rate of accepted Olympedia-format cells reported in DATA_PROVENANCE.md.");
resp("A5", ["Robustness check excluding the 1984-92 Olympic Games added (Appendix Table B1).",
            "LA84 cross-check of the 15 rounds with primary-sample athletes within the bandwidth: 2 rounds confirmed, 9 inconclusive (page text separates names from times, or the page returned holds another round), 4 not found; none contradicted (data/verification/la84_crosscheck_summary.csv)."]);
resp("A6", ["The handbook's notes on protests and appeals ('Cram advanced to semi-finals on protest') are now used to code appeal advancements. Scanning them corrected two hand rules that had been fitted to the outcome (1993 WC men's 1500 m heats: 5+4 with Bile on protest, not 5+5; 1993 WC men's steeplechase heats: 4+3 with Davis on protest, not 4+4), documented Cram (1991), Jepkosgei (2009), Baala (2011) and Rowbury (2009), and resolved Svoboda (2015, 'reinstated on appeal').",
            "Strong/weak link split among handbook-linked cells reported in DATA_PROVENANCE.md."]);
set("A7", "decision_rules", (S("A7").decision_rules || []).concat([
  "Indoor marks are identified by '(i)' in the venue and by 'Short Track' discipline names (WA's own indoor field is never set). Checked on the primary sample: every short-track row and 99.6% of rows from indoor-named meetings carry the flag; unflagged 60 m and December-February marks are outdoor races, mostly in the southern hemisphere.",
  "Duplicate season rows (the same athlete x season x discipline listed twice, always with the same mark) are collapsed to one row; 5,347 rows removed. This cannot change any season's best."]));
resp("A7", ["Of the 69 unretrievable profiles, 62 have WA placeholder identifiers (01486/01487) that WA's own results pages assign; only 3 came through the Olympedia link, and for those the working profile Wikidata records is merged in (C2). Re-linking would not recover the other 66.",
            "None of the 69 is within 2.3% of any cutoff (12.4% in rounds before a final); none is in the primary sample.",
            "The log shows 29 of the 69 were tried once; the text now says so instead of 'every attempt'.",
            "Blank-but-parsable profiles: every primary-sample athlete has a profile with study-event marks, and only one primary-sample athlete-season (a non-finalist outside the bandwidth) has a global-championship appearance in the outcome window with no profile marks that season.",
            "Count gap explained: 10,464 athletes in the results vs 10,460 profile requests; the 4 are the unlinked 1984-92 Olympians, who have no WA page."]);
resp("A9", "LA84 pointers are recorded in data/verification/la84_crosscheck_1984_92.csv and in the source fields of the hand tiebreaks.");
set("B1", "decision_rules", (S("B1").decision_rules || []).concat(["Exhibition races: a finalist who did not run the event's preceding round is dropped. A scan of every final found only the 2015 WC masters exhibition races (19 athletes), which WA labels as a second 'Final' of the event; no real finalist was dropped."]));
resp("B1", "Kept the participation rule as the definition (WA's results carry no race-type label that distinguishes exhibition races); its output was checked against every final.");
resp("C1", "The four flagged duplicates (Enang Mesode, Chen Wen-Xing, Sakak, Vargas) keep their link to the WA identifier that appears in our championship results, which is the same athlete, so later championships are attributed correctly; the working profile that Wikidata records for each is scraped and merged in (C2). Switching the link to Wikidata's identifier would have broken the championship attribution, so the linking rule is unchanged.");
set("C2", "method", "Second profiles found through Wikidata (data/clean/extra_profile_slugs.csv: Enang Mesode 14550131, Osland 14173688, Chen Wen-Xing 14549654, Sakak 14555198, Vargas 14555258) are scraped and merged into the profile that appears in the championship data: the second profile's season's bests and active years are added, and its biographical row is dropped. Where both profiles list the same season and discipline, the best mark is kept. Name changes (e.g., Stepanova/Rusanova, Kolesnichenko/Davydova, Sharmina/Martynova) were confirmed by date of birth.");
resp("D1", "Robustness check on rounds whose documented rule matches the advancers exactly added (Appendix Table B1).");
resp("E1", ["Appeal exclusions split into documented (Wikipedia marker, hand code, handbook note, in-race DQ reinstated, solo rerun) and presumed (output/tables/appeal_exclusions_split.csv).",
            "Sensitivity check treating presumed appeals as time qualifiers, in the cutoffs and as observations (Appendix Table B1).",
            "Bug found and fixed: for two later-disqualified automatic qualifiers whose original time had been recovered (Cakir Alptekin, 2012 OG; Mikhou, 2017 WC; 1500 m semi-finals), the place shift meant for lost times was also applied, pushing Rowbury (2012) and Mechaal (2017) to 6th and coding them as presumed appeals. Both are automatic qualifiers; no cutoff changed."]);
set("E2", "decision_rules", (S("E2").decision_rules || []).concat(["Multi-way ties with partial orderings: athletes ranked behind get 0.001 s per level (tie_resolutions.csv); athletes with the same level stay tied and get the same running variable."]));
resp("F1", ["B7 relabelled as documentary (the official report marks only Tuffour q); B2 labelled measured, unofficial; DQ10's source cited.",
            "Check dropping rounds with the outcome-ordered ties and B2 run in the secondary sample, where they are (Appendix Table B1)."]);
set("G1", "decision_rules", [
  "Their original marks set cutoffs and places for every other athlete (treatment is defined by what happened on the day).",
  "Athletes whose own result at the championship was annulled are NOT estimation observations: WA deletes annulled marks from profiles, and for every such athlete the annulment reaches over the outcome window, so their outcomes are missing rather than zero (6 in the primary sample). Including them is a sensitivity check.",
  "Rounds with a mark that could not be recovered are flagged and dropped in a sensitivity check.",
  "Athletes disqualified in the race who did not advance have no valid time and are excluded, as in the official results."]);
resp("G1", ["Changed in response to the audit: the narrower, measurement-based rule above replaces keeping these athletes as observations. A later sanction by itself is not grounds for exclusion.",
            "Robustness check excluding athletes ever sanctioned for doping, from outcomes only (G2).",
            "Svoboda (2015 WC 110 m H heat 2) resolved: reinstated on appeal (handbook), coded qJ."]);
p.steps.splice(p.steps.findIndex(s => s.id === "G1") + 1, 0, {
  id: "G2", stage: "Disqualifications", title: "Doping sanctions (sensitivity check only)",
  what: "Athletes ever sanctioned for doping, to check that the results do not depend on them.",
  method: "Sanctioned = a doping annulment in our own records at any championship, or a name + country match (birth date not contradicted) in Wikipedia's 'List of doping cases in athletics' or the Athletics Integrity Unit's Global List of Ineligible Persons (uploaded 01/07/2026). Every match for an athlete within 1% of a cutoff in the primary or secondary sample was reviewed one by one.",
  sources: [{ name: "Wikipedia, List of doping cases in athletics", url: "https://en.wikipedia.org/wiki/List_of_doping_cases_in_athletics" },
            { name: "Athletics Integrity Unit, Global List of Ineligible Persons", url: "https://www.athleticsintegrity.org/disciplinary-process/global-list-of-ineligible-persons" }],
  scripts: ["code/25_build_sanctions.R"], outputs: ["data/clean/sanctions_list.csv", "data/verification/hand_sanction_matches.csv"],
  decision_rules: ["Sanctioned athletes are dropped from the outcome observations only; they keep setting cutoffs and places.",
                   "Interpretation: the exclusion conditions on a post-treatment event (finalists are retested more), so it checks whether the results depend on these athletes rather than giving a cleaner causal estimate."] });
set("H1", "known_limitations", (S("H1").known_limitations || []).concat([
  "Hand-timed marks (mark ends in 'h') are converted as the WA scoring tables prescribe: +0.24 s up to 200 m and the sprint hurdles, +0.14 s at 300/400 m and 400 m hurdles; sensitivity checks use them as recorded or drop them.",
  "Indoor marks are kept for persistence and performance and scored on the outdoor tables; a sensitivity check uses WA's own (short-track) points."]));
resp("H1", ["'Best outdoor mark' wording in README.md corrected: the floor is the best mark in any discipline, indoors or outdoors.",
            "Scoring checkpoints completed: for each sex x event x target, the slowest listed time scoring at least the target (the sprint tables step by several points per 0.01 s, so 1,100 is not always listed exactly; the men's 100 m table was always present)."]);
resp("I1", "No change: design checks stay on all championships (author's decision); the analytic-sample balance result (pre-race points, p = 0.024) is reported in DATA_PROVENANCE.md.");
resp("J1", ["Every hand file now carries decision_date (first discussion in the working session's transcript) and source_url; data/verification/hand_source_screen.csv records which entries can affect the estimates.",
            "Blind second coding by a separate Claude session without access to the project: a seeded random 20 of the hand resolutions plus the remaining ASSUMPTION case (N31); agreement in data/verification/blind_recode_agreement.csv.",
            "Robustness check excluding rounds with any hand resolution (Appendix Table B1).",
            "Transparency: the analyses were not pre-registered, and some data-construction decisions were made after preliminary estimates had been seen (stated in Appendix A of the paper)."]);
fs.writeFileSync(F, JSON.stringify(p, null, 1));
console.log("steps:", p.steps.length);
