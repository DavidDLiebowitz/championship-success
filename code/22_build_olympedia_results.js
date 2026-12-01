// Round-by-round results for the 1984, 1988, and 1992 Olympic Games, which the World Athletics results database
// does not hold, built from cached Olympedia event pages (13_olympedia_rules.js) into the same JSON structure as
// the World Athletics results (02_scrape_championships.js), so that 03_parse_championships.js and every later
// script treat them exactly like the other championships.
//   * Athletes are identified by their World Athletics identifiers where 23_link_olympedia_wa.R links them
//     (data/clean/olympedia_wa_links.csv); unlinked athletes get the identifier "OLY<Olympedia athlete id>".
//   * As in World Athletics' own results, athletes whose results were later annulled are listed as "DQ" without a
//     time or place; their original marks are restored by 15_recover_dq_marks.R from olympedia_dq_marks.csv.
// Output: data/raw/championships_olympedia/<year>_OG_<event>.json
// Usage: node 22_build_olympedia_results.js            (also writes data/clean/olympedia_athletes.csv, the list of
//        athletes to link)
const fs = require("fs"), path = require("path");
const RAW = "../data/raw/olympedia", OUT = "../data/raw/championships_olympedia"; fs.mkdirSync(OUT, { recursive: true });
const ED = { 21: 1984, 22: 1988, 23: 1992 };
const GAMES = { 1984: ["Games of the XXIII Olympiad", "1984-07-28"], 1988: ["Games of the XXIV Olympiad", "1988-09-17"],
                1992: ["Games of the XXV Olympiad", "1992-07-25"] };
const EV = [[/^100 metres, /, "100 Metres"], [/^200 metres, /, "200 Metres"], [/^400 metres, /, "400 Metres"], [/^800 metres, /, "800 Metres"],
  [/^1,500 metres, /, "1500 Metres"], [/^3,000 metres, Women/, "3000 Metres"], [/^5,000 metres, /, "5000 Metres"], [/^10,000 metres, /, "10,000 Metres"],
  [/^100 (\/ 80 )?metres Hurdles/, "100 Metres Hurdles"], [/^110 metres Hurdles, /, "110 Metres Hurdles"], [/^400 metres Hurdles, /, "400 Metres Hurdles"],
  [/^(Steeplechase|3,000 metres Steeplechase)/, "3000 Metres Steeplechase"]];
const RACE = h => /^Preliminary/i.test(h) ? "Preliminary Round - Heat" : /^(Round One|Heats|First Round)/i.test(h) ? "Round 1 - Heat" :
  /^(Round Two|Quarter)/i.test(h) ? "Quarterfinal - Heat" : /^Semi/i.test(h) ? "Semifinal - Heat" : /^Final/i.test(h) ? "Final" : null;
const strip = s => s.replace(/<[^>]+>/g, " ").replace(/&nbsp;/g, " ").replace(/&#39;/g, "'").replace(/&amp;/g, "&").replace(/\s+/g, " ").trim();
const MON = { January: "01", February: "02", March: "03", April: "04", May: "05", June: "06", July: "07", August: "08", September: "09",
              October: "10", November: "11", December: "12" };
const isoDate = s => { const m = (s || "").match(/(\d{1,2}) (\w+) (\d{4})/); return m ? `${m[3]}-${MON[m[2]]}-${m[1].padStart(2, "0")}` : ""; };
// World Athletics style name: given names, then the family name in capitals
const waName = n => { const p = n.trim().split(" "); return p.length > 1 ? p.slice(0, -1).join(" ") + " " + p[p.length - 1].toUpperCase() : n.toUpperCase(); };
const slugify = s => s.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");

const LINK = "../data/clean/olympedia_wa_links.csv", links = new Map();
if (fs.existsSync(LINK)) {
  const L = fs.readFileSync(LINK, "utf8").trim().split(/\r?\n/); const h = L[0].split(",");
  for (const line of L.slice(1)) { const v = line.match(/("([^"]|"")*"|[^,]*)(,|$)/g).map(x => x.replace(/,$/, "").replace(/^"|"$/g, "").replace(/""/g, '"'));
    const o = Object.fromEntries(h.map((k, i) => [k, v[i]])); links.set(o.olympedia_id, o); }
}
const athletes = new Map();
function competitor(oid, name, noc) {
  if (!athletes.has(oid)) athletes.set(oid, { olympedia_id: oid, name, noc });
  const l = links.get(oid);
  if (l && l.wa_aa_id) return { iaafId: l.wa_id ? +l.wa_id : null, urlSlug: l.wa_slug, name: l.wa_name, birthDate: l.wa_dob_raw || null };
  return { iaafId: null, urlSlug: `olympedia/${slugify(name)}-OLY${oid}`, name: waName(name), birthDate: (l && l.olympedia_dob_raw) || null };
}
// one results table -> rows
function parseTable(t, date) {
  const head = (t.match(/<thead>([\s\S]*?)<\/thead>/) || [, ""])[1];
  const cols = [...head.matchAll(/<th[^>]*>([\s\S]*?)<\/th>/g)].map(x => strip(x[1]));
  if (cols[0] !== "Pos") return null;
  const ti = cols.findIndex(c => /^(Time|Mark)/i.test(c)), wi = cols.findIndex(c => /^Wind/i.test(c));
  const out = [];
  for (const r of t.split(/<tr[^>]*>/).slice(1)) {
    const tds = [...r.matchAll(/<td[^>]*>([\s\S]*?)<\/td>/g)].map(x => x[1]); if (tds.length < 3) continue;
    const a = r.match(/href="\/athletes\/(\d+)">([^<]+)</); if (!a) continue;
    const noc = (r.match(/href="\/countries\/([A-Z]{3})"/) || [])[1] || "";
    const pos = strip(tds[0]); let mark = ti >= 0 ? strip(tds[ti] || "") : "";
    const q = (r.match(/<abbrev title="Qualified[^"]*">(Q|q)<\/abbrev>/) || [])[1] || "";
    const note = (r.match(/class="footnote" href="#" title="([^"]*)"/) || [])[1] || "";
    let place = /^=?\d+$/.test(pos) ? pos.replace("=", "") : "";
    if (/^DQ$/i.test(pos)) { mark = "DQ"; place = ""; }                         // annulled: original time restored by 15
    else if (/^(DNF|DNS|AC)$/i.test(pos)) { mark = pos.toUpperCase() === "AC" ? "DNF" : pos.toUpperCase(); place = ""; }
    mark = mark.replace(/\s*\(.*\)$/, "").replace(/^\[|\]$/g, "");
    out.push({ competitor: competitor(a[1], strip(a[2]), noc), nationality: noc, place, mark, wind: wi >= 0 ? strip(tds[wi] || "") : null,
               remark: [q, note].filter(Boolean).join("; "), olympedia_id: a[1], date });
  }
  return out;
}
const byYear = {};
for (const f of fs.readdirSync(RAW).filter(f => /^res\d+\.html$/.test(f))) {
  const h = fs.readFileSync(path.join(RAW, f), "utf8");
  const ed = (h.match(/<a href="\/editions\/(\d+)">/) || [])[1]; if (!ED[ed]) continue;
  const title = strip((h.match(/<title>([^<]*)<\/title>/) || [, ""])[1]).replace(/^Olympedia – /, "");
  const ev = EV.find(([re]) => re.test(title)); if (!ev) continue;
  const sex = /Women$/.test(title) ? "Women's" : "Men's";
  const races = [];
  for (const part of h.split(/<h2>/).slice(1)) {
    const head = strip(part.split("</h2>")[0]); const race = RACE(head); if (!race) continue;
    const rdate = isoDate(((part.match(/<th>Date<\/th><td>([^<]*)/) || [])[1]) || "");
    const heats = part.split(/<h3>/);
    if (heats.length > 1) {
      for (const hp of heats.slice(1)) {
        const hn = +((hp.match(/^Heat #(\d+)|^Semi-Final #?(\d+)|^Quarter-Final #?(\d+)|#(\d+)/) || []).slice(1).find(Boolean) || 0); if (!hn) continue;
        const hdate = isoDate(((hp.match(/<th>Date<\/th><td>([^<]*)/) || [])[1]) || "") || rdate;
        const t = (hp.match(/<table class="table table-striped">([\s\S]*?)<\/table>/) || [])[1]; if (!t) continue;
        const res = parseTable(t, hdate); if (res && res.length) races.push({ race, raceNumber: hn, date: hdate, results: res });
      }
    } else {
      const t = (part.match(/<table class="table table-striped">([\s\S]*?)<\/table>/) || [])[1]; if (!t) continue;
      const res = parseTable(t, rdate); if (res && res.length) races.push({ race, raceNumber: 1, date: rdate, results: res });
    }
  }
  const y = ED[ed]; (byYear[y] = byYear[y] || []).push({ event: `${sex} ${ev[1]}`, file: f, races });
}
let n = 0;
for (const [y, evs] of Object.entries(byYear)) for (const e of evs) {
  const c = { type: "OG", year: +y, name: GAMES[y][0], startDate: GAMES[y][1], source: "Olympedia " + e.file };
  fs.writeFileSync(path.join(OUT, `${y}_OG_${slugify(e.event)}.json`), JSON.stringify({ competition: c, data: [{ event: e.event, races: e.races }] }));
  n += e.races.reduce((s, r) => s + r.results.length, 0);
}
const esc = v => /[",\n]/.test(String(v)) ? '"' + String(v).replace(/"/g, '""') + '"' : String(v);
fs.writeFileSync("../data/clean/olympedia_athletes.csv", "olympedia_id,name,noc\n" + [...athletes.values()].map(a => [a.olympedia_id, a.name, a.noc].map(esc).join(",")).join("\n") + "\n");
console.log("events:", Object.values(byYear).flat().length, "; athlete-rounds:", n, "; athletes:", athletes.size, "; linked:", [...athletes.keys()].filter(k => links.has(k) && links.get(k).wa_aa_id).length);
