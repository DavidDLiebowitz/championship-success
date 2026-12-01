# Brief: independent audit of a data-construction pipeline

You are an independent reviewer. Your job is to assess, critically and fairly, whether each data-gathering, harmonization, linking, validation and hand-check step described in `data_provenance_manifest.json` was appropriate. The data support an academic paper. Your assessment should be one a skeptical referee or replicator would find credible.

## Ground rules

- **Use only this folder and the public web.** Do not open, search or list files anywhere else on this computer, including any folder named "Championship Success". The test is whether the documented procedures stand on their own.
- **Time budget: about one hour in total.** As a guide:
  - about 10 minutes to read the manifest;
  - about 35 minutes to assess the steps and run spot checks;
  - about 15 minutes to write the report.

  If you run short, prioritize the steps that most affect who is treated and who is not: D1, E1, E2, F1, G1, J1.
- **Do not repeat the full collection.** Verify procedures by *sampling*:
  - **Total web requests: about 40 at most.** Wait at least 3 seconds between requests to the same site.
  - **worldathletics.org pages: at most 10.** The WA media server (media.aws.iaaf.org) is fine for a few PDFs.
  - **Never download the WA Statistics Handbook PDF** (850 pages), and never download full LA84 PDFs. Use the LA84 page-text API described in step A9.
  - **Use a plain, honest user agent.** Do not spoof browser headers, use private API keys or tokens, or retry around a block.
  - **If a site refuses (403, 429, a challenge page),** record that and move on. A refusal is not evidence against the procedure.
- **Do not edit `data_provenance_manifest.json`.** Write only the two output files below.

## What to assess

For every step in `steps` (A1-J1), judge:
1. **Appropriateness.** Is the procedure a sound way to get what the paper needs? Is the order of authority among sources sensible? Are the decision rules defensible?
2. **Consistency.** Do the records (`records`) and counts (`counts`) match what the step says was done? Flag internal contradictions.
3. **Risk to the estimates.** Could an error or judgment call in this step move athletes across the treatment cutoff, or bias outcomes, in a way that correlates with treatment?
4. **Documentation.** Could a third party reproduce or check the step from the description?

Give particular attention to these judgment calls:
- **Ties no source can break** (F1). Ordering tied athletes by who advanced (cases B3, B6, B7, D2-D5 in `hand_tiebreaks`). Is this defensible, and could it mechanically bias estimates at the cutoff?
- **Annulled results** (G1). Keeping athletes whose results were later annulled for doping, treated if they advanced, with original marks restored.
- **Measured thousandths** (A8). Measuring thousandths from photo-finish images (case B2, 2009).
- **Rule tolerance** (D1). The +4/-2 tolerance when matching documented rules to observed advancers.
- **Presumed appeal advancements** (E1). Excluding advancers presumed to be referee or jury decisions when markers are missing.
- **Linking Olympians** (C1). Fuzzy matching of 1984-1992 Olympians to WA identifiers.
- **Blank profiles** (A7). The handling of profiles that loaded blank, including deleting and re-requesting the 80 profiles saved on the first day.
- **Hand verification** (J1). One person did all of it. Is the logging (`hand_resolutions`) enough for others to audit?
- **Indoor marks and scoring** (A7, H1). WA profiles mix indoor marks into season's bests without flagging them. The author keeps indoor marks for persistence and performance, and scores every study-event mark, indoors or out, on the official outdoor tables (`scoring_table_checkpoints`). Is this reasonable for a floor threshold of 1,100 points? Could it bias outcomes in a way correlated with treatment?
- **Exhibition races** (B1). The 2015 masters exhibition races are dropped (`exhibition_finalists_excluded`) by the rule "finalists who did not run the preceding round". Is the rule sound, and could it wrongly drop real finalists anywhere?
- **Pre-race covariates** (H1). Covariates built on the pre-championship best exclude the championship race, because that race determines the running variable. Is that the right definition?
- **Unretrievable profiles** (A7). 69 profiles never loaded (`profile_errors_open`). Is it adequate to leave them missing, given that none is in the primary sample?

## Spot checks

Sample from the records and check against the cited public sources. Suggested minimum:
- **3 tiebreaks.** At least one from a WA PDF (e.g., A3), one from the LA84 API (e.g., B4), and one assumed from outcome. For the last, check that no public source does distinguish the athletes.
- **3 hand-verified round rules.** Check against Wikipedia or Olympedia.
- **2 recovered marks of later-disqualified athletes.**
- **2 Olympedia-to-WA links.** Check via Wikidata or the profiles.
- **3 athlete profiles** from `profile_sample` (and any in `profiles_still_missing`). Confirm the page loads and shows season's bests consistent with the procedure.
- **1 calendar or results page** from A1/A2. Confirm the URL patterns still work.

Record every check: what you requested, what you expected, what you found.

## Outputs (write both in this folder)

1. **`AUDIT_REPORT.md`**, for humans, at most about 4 pages:
   - a one-paragraph overall verdict;
   - a table with one row per step: step, verdict, main concern, recommended action;
   - the spot checks performed and their results;
   - a short list of the most important recommendations, ranked.
2. **`audit_findings.json`**, machine-readable:
   ```json
   {
     "overall_verdict": "...",
     "steps": [{"id": "D1", "verdict": "appropriate | appropriate_with_caveats | concern | cannot_assess",
                "severity": "none | low | medium | high", "assessment": "...", "recommendations": ["..."]}],
     "spot_checks": [{"step": "F1", "record": "...", "request": "<url>", "expected": "...", "found": "...", "result": "confirmed | contradicted | inconclusive | refused"}],
     "time_spent_minutes": 0, "web_requests": 0
   }
   ```

Be specific and evidence-based. Separate clear errors from judgment calls you would have made differently. Note where the description is too thin to assess.
