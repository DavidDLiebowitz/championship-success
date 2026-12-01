# Brief: blind re-coding of 21 qualification cases

You are a second coder. For an academic paper, a first coder resolved cases where an automated check found that an athlete's advancement from a heat at the World Athletics Championships or the Olympic Games did not fit the documented qualification rule and the times. Your job is to resolve each case **independently**, from public sources, without seeing the first coder's answers. Your answers will be compared with theirs and the agreement rate reported.

## Ground rules

- **Use only this folder and the public web.** Do not open, search or list files anywhere else on this computer, including any folder whose name contains "Championship Success". Independence is the point.
- **Time: about 45 minutes in total.**
- **Web requests: about 40 at most**, with at least 3 seconds between requests to the same site. At most 10 pages on worldathletics.org. The WA media server (media.aws.iaaf.org) is fine for a few results PDFs.
- **Do not download** the WA Statistics Handbook PDFs (about 850 pages) or full LA84 PDFs. For Olympic Games, the LA84 digital library's page-text API is fine: search with `https://digital.la84.org/digital/bl/dmwebservices/index.php?q=dmQuery/p17103coll8/CISOSEARCHALL^Name1+Name2^all^and/title/title/40/1/0/0/0/0/json`, then read a page's OCR text with `.../index.php?q=dmGetItemInfo/p17103coll8/<pointer>/json` (field `full`).
- **Use a plain, honest user agent.** No spoofed browser headers, private API keys or tokens, and no retrying around a block. If a site refuses, record that and move on.
- Wikipedia's Q/q colouring is often added by editors from the outcome, so treat it as weak evidence on its own when it conflicts with the times.

## Inputs

- `cases.csv`: one row per case: championship, event, round, heat, athlete, and what the automated check flagged (`mismatch`). The mismatch text describes the flag, not an answer.
- `rounds/<case_id>.csv`: the round's results as they appear in our data: heat, place, name, country, mark as World Athletics now lists it ("DQ" may mean a later doping annulment), and whether the athlete appeared in the next round.

## For each case, decide

1. **The qualification rule that applied:** automatic places per heat (k) and fastest-loser time places (q), e.g., "3+6".
2. **What explains the flag**, in one or two sentences. Typical explanations:
   - a tie at 0.01 s broken by thousandths or by an official ranking;
   - an athlete whose result was later annulled but who took a place on the day;
   - an advancement by referee or jury decision, or on protest;
   - a withdrawal;
   - a different rule from the one documented;
   - an error in the results.
3. **The flagged athlete's correct status:** automatic qualifier, time qualifier, advanced by appeal or decision, or did not advance.
4. **Your source** (URL, or PDF and page, or LA84 pointer), and your **confidence** (high / medium / low). If no source settles it, say so and give your best reading with low confidence.

## Output (write in this folder)

`recode.csv`, with columns: `case_id, rule, explanation, athlete_status, source, confidence, notes`.

End with a short summary: how many cases you resolved with high confidence, and which you could not settle.
