# Raw data sources

The raw source material is not redistributed in this repository. Each source below is public. The scripts in `code/` re-create the raw cache in `data/raw/` from these sources, requesting each page once, politely, and never working around a block. The cleaned data (`data/clean/`) and every hand-verification record (`data/verification/`) are included, so the analysis (`08`–`10`) reproduces without re-scraping.

| Source | URL | Retrieved | Used by |
|---|---|---|---|
| World Athletics competition calendar and results pages (World Championships 1983–2025, Olympic Games 1996–2024) | https://worldathletics.org/competition/calendar-results ; results pages such as https://worldathletics.org/results/world-athletics-championships/2005/10th-iaaf-world-championships-in-athletics-6937596/women/100-metres-hurdles/semi-final/result | November 2026 | `01`, `02`, `03` |
| World Athletics athlete profiles | https://worldathletics.org/athletes/<country>/<name>-<id> | 25–27 November 2026 | `04`, `07` |
| World Athletics official results PDFs and photo-finish images | https://media.aws.iaaf.org/competitiondocuments/pdf/<competition>/<file>.pdf ; https://media.aws.iaaf.org/competitiondocuments/photofinish/<competition>/<file>.jpg | November 2026 | `21`; hand tiebreaks |
| World Athletics Championships Statistics Handbook, Doha 2019 edition | published by World Athletics (PDF, about 850 pages) | November 2026 | `11`; hand verification |
| World Athletics Scoring Tables of Athletics, 2025 edition | published by World Athletics (PDF) | November 2026 | `24` |
| Olympedia (1984–1992 Olympic results; round formats, Q/q marks, annulled times) | https://www.olympedia.org | November 2026 | `13`, `19`, `22`, `23a` |
| Wikidata (Olympedia ID P8286 ↔ World Athletics ID P1146) | https://query.wikidata.org | November 2026 | `23b` |
| Wikipedia event pages (rules, qualification markers, struck-through annulled results) | https://en.wikipedia.org (e.g., "1991 World Championships in Athletics – Men's 1500 metres") | November 2026 | `05`, `06`, `12`, `17`, `18` |
| LA84 Foundation digital library, official Olympic reports (page-text API; no PDF downloads) | https://digital.la84.org/digital/collection/p17103coll8 | November 2026 | `26`; hand tiebreaks |
| Wikipedia, List of doping cases in athletics | https://en.wikipedia.org/wiki/List_of_doping_cases_in_athletics | 27 November 2026 | `25` |
| Athletics Integrity Unit, Global List of Ineligible Persons (uploaded 1 July 2026) | https://www.athleticsintegrity.org/disciplinary-process/global-list-of-ineligible-persons | 28 November 2026 | `25` |

Individual pages cited for specific hand decisions (news reports, results PDFs, Wikipedia event pages) are recorded in the `source_url` column of each file in `data/verification/`.
