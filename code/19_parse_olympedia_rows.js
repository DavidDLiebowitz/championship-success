// Row-level parse of cached Olympedia result pages (data/raw/olympedia/res*.html): every athlete's place
// within each heat, as Olympedia reports it (tied places are marked "=", e.g. "=3"), and the time shown.
// Used to check how tied times at the qualifying cutoff were ranked (20_resolve_ties.R).
// Output: data/clean/olympedia_rows.csv
const fs = require("fs"), path = require("path");
const DIR = "../data/raw/olympedia";
const ED = { 21: 1984, 22: 1988, 23: 1992, 24: 1996, 25: 2000, 26: 2004, 53: 2008, 54: 2012, 59: 2016, 61: 2021 };
const strip = s => s.replace(/<[^>]+>/g, "").replace(/&nbsp;/g, " ").replace(/\s+/g, " ").trim();
const rows = [];
for (const f of fs.readdirSync(DIR).filter(f => /^res\d+\.html$/.test(f))) {
  const h = fs.readFileSync(path.join(DIR, f), "utf8");
  const ed = (h.match(/<a href="\/editions\/(\d+)">/) || [])[1]; if (!ED[ed]) continue;
  const title = strip((h.match(/<title>([^<]*)<\/title>/) || [, ""])[1]).replace(/^Olympedia – /, "");
  // walk the page in order: round headings (h2), heat headings (h3), and result tables
  const re = /<h2>([\s\S]*?)<\/h2>|<h3>([\s\S]*?)<\/h3>|<table class="table table-striped">([\s\S]*?)<\/table>/g;
  let round = "", heat = "", m;
  while ((m = re.exec(h))) {
    if (m[1] !== undefined) { round = strip(m[1]); heat = ""; continue; }
    if (m[2] !== undefined) { heat = strip(m[2]); continue; }
    const t = m[3]; const head = (t.match(/<thead>([\s\S]*?)<\/thead>/) || [, ""])[1];
    const cols = [...head.matchAll(/<th[^>]*>([\s\S]*?)<\/th>/g)].map(x => strip(x[1]));
    if (cols[0] !== "Pos" || !round) continue;                 // skip the summary table and info tables
    const ti = cols.findIndex(c => /^(Time|Mark)/i.test(c)); const ci = cols.indexOf("Competitor");
    for (const r of t.split(/<tr[^>]*>/).slice(1)) {
      const cells = [...r.matchAll(/<td[^>]*>([\s\S]*?)<\/td>/g)].map(x => strip(x[1]));
      if (cells.length < 3) continue;
      rows.push({ year: ED[ed], event: title, round, heat, pos: cells[0], name: cells[ci] || "", time: ti >= 0 ? cells[ti] || "" : "", file: f });
    }
  }
}
const esc = v => /[",\n]/.test(String(v)) ? '"' + String(v).replace(/"/g, '""') + '"' : String(v);
const keys = ["year", "event", "round", "heat", "pos", "name", "time", "file"];
fs.writeFileSync("../data/clean/olympedia_rows.csv", [keys.join(","), ...rows.map(o => keys.map(k => esc(o[k])).join(","))].join("\n") + "\n");
console.log("rows", rows.length, "tied places", rows.filter(r => r.pos.startsWith("=")).length);
