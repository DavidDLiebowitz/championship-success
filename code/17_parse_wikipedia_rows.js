// Full row-level parse of the cached Wikipedia event pages (05_fetch_wikipedia.js), keeping rows that the earlier
// parser (06) dropped: athletes later disqualified, whose original time is shown struck through (<s>, <del>) or
// with "DSQ"/"DQ" in place of the rank, and qualification marks (Q, q, qR, qJ, qr) in the notes.
// Columns are identified from each table's header row (Rank/Place, Heat, Lane, Name/Athlete, Nation, Time/Result,
// Notes). Round and heat come from section headings ("Round 1", "Heats", "Semifinals", "Heat 2") or a Heat column.
// Output: data/clean/wikipedia_rows_full.csv
const fs = require("fs"), path = require("path");
const DIR = "../data/raw/wikipedia";
const roundOf = h => /^(Preliminary|Qualif.*round|Prelim)/i.test(h) ? "P" :
  /^(Round 1|Round one|Heats|First round|Qualifying heats)\b/i.test(h) ? "H" :
  /^(Quarter|Round 2|Second round)/i.test(h) ? "QF" : /^Semi/i.test(h) ? "SF" : /^Final/i.test(h) ? "F" : null;
const clean = s => s.replace(/<(s|del)\b[^>]*>/g, "[s]").replace(/<\/(s|del)>/g, "[/s]").replace(/<sup[^>]*>.*?<\/sup>/g, " ")
  .replace(/<[^>]+>/g, " ").replace(/&#160;|&nbsp;/g, " ").replace(/&amp;/g, "&").replace(/&#91;.*?&#93;/g, " ").replace(/\s+/g, " ").trim();
const TIME = /(\d{1,2}:\d{2}(?:\.\d{1,3})?|\d{1,2}\.\d{2,3})/;
const out = [];
for (const f of fs.readdirSync(DIR).filter(f => f.endsWith(".json"))) {
  const [y, type, sex, ...d] = f.replace(".json", "").split("_"); const disc = d.join("_");
  let j; try { j = JSON.parse(fs.readFileSync(path.join(DIR, f), "utf8")); } catch (e) { continue; }
  const html = j && (j.html || (j.parse && (j.parse.text["*"] || j.parse.text))); if (typeof html !== "string") continue;
  // walk headings and tables in document order
  const toks = html.split(/(?=<h[2-5][\s>])|(?=<table)/);
  let round = null, heat = null;
  for (const t of toks) {
    const hm = t.match(/^<h([2-5])[^>]*>([\s\S]*?)<\/h\1>/);
    if (hm) { const h = clean(hm[2]).replace(/\s*\[ ?edit.*$/i, "");
      const r = roundOf(h); if (r) { round = r; heat = null; }
      const hh = h.match(/^(?:Heat|Semifinal|Semi-final|Quarterfinal|Quarter-final|Race)\s*(\d+)/i); if (hh) heat = +hh[1];
      continue; }
    if (!t.startsWith("<table") || !/wikitable/.test(t.slice(0, 300)) || !round) continue;
    const rows = t.split(/<tr[^>]*>/).slice(1);
    if (!rows.length) continue;
    const head = rows[0].split(/<\/t[hd]>/).map(c => clean(c).toLowerCase());
    const col = re => head.findIndex(h => re.test(h));
    const ci = { rank: col(/^(rank|place|pos)/), heat: col(/^heat/), name: col(/^(name|athlete|competitor)/),
                 nat: col(/^(nation|nationality|country|noc)/), time: col(/^(time|result|mark)/), notes: col(/^(notes|note|qual)/) };
    if (ci.name < 0 || ci.time < 0) continue;
    for (const r of rows.slice(1)) {
      const cells = r.split(/<\/t[hd]>/).map(clean);
      if (cells.length < Math.max(ci.name, ci.time) + 1) continue;
      const name = (cells[ci.name] || "").replace(/\[\/?s\]/g, "").trim(); if (!name || /^name$/i.test(name)) continue;
      const tcell = cells[ci.time] || "", notes = ci.notes >= 0 ? (cells[ci.notes] || "") : "";
      const tm = tcell.replace(/\[\/?s\]/g, "").match(TIME);
      const all = (cells[ci.rank] || "") + " " + tcell + " " + notes;
      const dq = /\bD(S)?Q\b|\[s\]/.test(all) ? 1 : 0;
      const q = (notes.match(/\b(qR|qJ|qr|Q|q)\b/) || tcell.match(/\b(qR|qJ|qr|Q|q)\b/) || [])[1] || "";
      out.push({ year: +y, type, sex, disc, round, heat: ci.heat >= 0 ? (cells[ci.heat].match(/\d+/) || [""])[0] : (heat ?? ""),
        rank: (cells[ci.rank] || "").replace(/\[\/?s\]/g, "").trim(), name, nat: ci.nat >= 0 ? cells[ci.nat] : "",
        time: tm ? tm[1] : "", struck: /\[s\]/.test(tcell) ? 1 : 0, dq, qual: q, notes: notes.slice(0, 120), file: f });
    }
  }
}
const esc = s => /[",\n]/.test(String(s)) ? `"${String(s).replace(/"/g, '""')}"` : s;
const keys = ["year","type","sex","disc","round","heat","rank","name","nat","time","struck","dq","qual","notes","file"];
fs.writeFileSync("../data/clean/wikipedia_rows_full.csv", [keys.join(","), ...out.map(o => keys.map(k => esc(o[k])).join(","))].join("\n") + "\n");
console.log(out.length, "rows;", out.filter(o => o.dq).length, "disqualified/struck rows;", out.filter(o => o.qual).length, "with Q/q marks");
