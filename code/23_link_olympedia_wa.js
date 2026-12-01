// Link athletes in the 1984-1992 Olympic results (Olympedia) to World Athletics identifiers by fuzzy matching.
// Candidates are the World Athletics athletes in our championship results (World Championships 1983-2025 and
// Olympic Games 1996-2024), so that later championships are attributed to the same athlete. An athlete who never
// appears in those results cannot be matched; they keep an Olympedia-based identifier, and their later global
// championship counts are correctly zero.
// Order: (0) hand decisions; (1) Wikidata records the Olympedia-to-World Athletics link and the WA athlete is in our
// data; (2) fuzzy matching on names, birth dates, and countries (below); (3) Wikidata records a WA profile for an
// athlete not otherwise in our data. Disagreements between (2) and Wikidata are listed for review.
// Matching (same sex required):
//   name score  = Jaro-Winkler similarity of the family names (best over token orderings, so that family-name-first
//                 names such as "Su Bingtian" match), combined with agreement of the given names (full, or initial);
//   birth date  = exact date, same year (where one source gives only the year), different, or missing;
//   country     = same, compatible (a successor state of the URS/EUN, GDR/FRG, TCH, or YUG), or different.
// Decision rules (in order):
//   A. exact birth date and name score >= 0.80                                  -> link ("dob+name")
//   B. same birth year, name score >= 0.92, country same/compatible               -> link ("year+name+country")
//   C. birth date missing on one side, name score >= 0.96, country same/compatible, and the WA athlete competed
//      at a global championship within 8 years of the Games                       -> link ("name+country")
//   Candidates that contradict on birth date (different full dates) are never linked. If more than one candidate
//   qualifies under the strongest rule that applies, the case is listed for review instead of linked.
// Outputs: data/clean/olympedia_wa_links.csv (every Olympedia athlete, with the link or blank);
//          data/verification/olympedia_link_review.csv (ambiguous or near-miss cases for hand checking).
// Hand decisions in data/verification/hand_olympedia_links.csv (olympedia_id, wa_aa_id; blank wa_aa_id = no link)
// override everything.
const fs = require("fs");
const csv = f => { const L = fs.readFileSync(f, "utf8").replace(/^﻿/, "").trim().split(/\r?\n/); const h = L[0].split(",");
  return L.slice(1).map(line => { const v = []; let cur = "", q = false;
    for (let i = 0; i < line.length; i++) { const c = line[i];
      if (q) { if (c === '"' && line[i + 1] === '"') { cur += '"'; i++; } else if (c === '"') q = false; else cur += c; }
      else if (c === '"') q = true; else if (c === ",") { v.push(cur); cur = ""; } else cur += c; }
    v.push(cur); return Object.fromEntries(h.map((k, i) => [k, v[i] ?? ""])); }); };
const norm = s => (s || "").normalize("NFD").replace(/[̀-ͯ]/g, "").replace(/ß/g, "ss").replace(/[łŁ]/g, "l").replace(/[øØ]/g, "o")
  .toLowerCase().replace(/[^a-z ]+/g, " ").replace(/\s+/g, " ").trim();
function jw(a, b) {
  if (a === b) return 1; if (!a || !b) return 0;
  const md = Math.max(0, Math.floor(Math.max(a.length, b.length) / 2) - 1), am = new Array(a.length).fill(false), bm = new Array(b.length).fill(false);
  let m = 0; for (let i = 0; i < a.length; i++) for (let j = Math.max(0, i - md); j < Math.min(b.length, i + md + 1); j++) if (!bm[j] && a[i] === b[j]) { am[i] = bm[j] = true; m++; break; }
  if (!m) return 0; let t = 0, k = 0; for (let i = 0; i < a.length; i++) if (am[i]) { while (!bm[k]) k++; if (a[i] !== b[k]) t++; k++; }
  const j = (m / a.length + m / b.length + (m - t / 2) / m) / 3; let p = 0; while (p < 4 && a[p] === b[p]) p++; return j + p * 0.1 * (1 - j);
}
const MON = { jan: 1, feb: 2, mar: 3, apr: 4, may: 5, jun: 6, jul: 7, aug: 8, sep: 9, oct: 10, nov: 11, dec: 12, january: 1, february: 2, march: 3,
  april: 4, june: 6, july: 7, august: 8, september: 9, october: 10, november: 11, december: 12 };
// -> {y, m, d} (m, d may be null)
const dobWA = s => { let m = (s || "").match(/^(\d{2})-(\d{2})-(\d{4})$/); if (m) return { y: +m[3], m: +m[2], d: +m[1] };
  m = (s || "").match(/(\d{4})$/); return m ? { y: +m[1], m: null, d: null } : null; };
const dobOly = s => { let m = (s || "").match(/^(\d{1,2}) (\w+) (\d{4})/); if (m && MON[m[2].toLowerCase()]) return { y: +m[3], m: MON[m[2].toLowerCase()], d: +m[1] };
  m = (s || "").match(/(?:^|\s)(\d{4})(?:\s|$)/); return m ? { y: +m[1], m: null, d: null } : null; };
const dobCmp = (a, b) => !a || !b ? "missing" : a.y !== b.y ? "different" : (a.d && b.d) ? (a.m === b.m && a.d === b.d ? "exact" : "different") : "year";
const SUCC = { URS: ["RUS", "UKR", "BLR", "KAZ", "UZB", "EST", "LAT", "LTU", "GEO", "ARM", "AZE", "MDA", "KGZ", "TJK", "TKM", "EUN", "URS"],
  EUN: ["RUS", "UKR", "BLR", "KAZ", "UZB", "GEO", "ARM", "AZE", "MDA", "KGZ", "TJK", "TKM", "URS", "EUN"], GDR: ["GER", "GDR"], FRG: ["GER", "FRG"],
  TCH: ["CZE", "SVK", "TCH"], YUG: ["SRB", "CRO", "SLO", "BIH", "MKD", "MNE", "SCG", "YUG", "IOP"], IOP: ["SRB", "MNE", "SCG", "YUG", "IOP"] };
const ctry = (o, w) => o === w ? "same" : ((SUCC[o] || []).includes(w) || (SUCC[w] || []).includes(o)) ? "compatible" : "different";

// World Athletics pool: one entry per athlete in our championship results
const pool = new Map();
for (const r of csv("../data/clean/championship_results.csv")) {
  if (!/^\d+$/.test(r.aa_id)) continue;                      // skip athletes without a World Athletics identifier
  let p = pool.get(r.aa_id);
  if (!p) { const toks = r.name.split(" "), fam = toks.filter(t => t.length > 1 && t === t.toUpperCase() && /[A-Z]/.test(t));
    p = { aa_id: r.aa_id, wa_id: r.wa_id, slug: r.slug, name: r.name, dob_raw: r.dob, dob: dobWA(r.dob), sex: r.sex, countries: new Set(),
          fam: norm(fam.join(" ")), given: norm(toks.filter(t => !fam.includes(t)).join(" ")), years: new Set() }; pool.set(r.aa_id, p); }
  p.countries.add(r.country); p.years.add(+r.comp_year);
}
const P = [...pool.values()];
// Olympedia athletes, with their biographies and the Games they ran in
const ath = csv("../data/clean/olympedia_athletes.csv");
const bio = new Map(fs.existsSync("../data/clean/olympedia_athlete_bio.csv") ? csv("../data/clean/olympedia_athlete_bio.csv").map(b => [b.olympedia_id, b]) : []);
const games = new Map();
for (const f of fs.readdirSync("../data/raw/championships_olympedia")) { const j = JSON.parse(fs.readFileSync("../data/raw/championships_olympedia/" + f));
  const sex = /^Women/.test(j.data[0].event) ? "F" : "M";
  for (const r of j.data[0].races) for (const x of r.results) { const g = games.get(x.olympedia_id) || { years: new Set(), sex }; g.years.add(j.competition.year); games.set(x.olympedia_id, g); } }
// Wikidata crosswalk (23b_wikidata_olympedia_wa.js): Olympedia id -> World Athletics codes (leading zeros dropped)
const byCode = new Map(P.map(p => [p.aa_id.replace(/^0+/, ""), p]));
const wdata = new Map();
if (fs.existsSync("../data/clean/wikidata_olympedia_wa.csv")) for (const r of csv("../data/clean/wikidata_olympedia_wa.csv")) {
  const c = r.wa_code.replace(/^0+/, ""); if (!/^\d+$/.test(c)) continue; const v = wdata.get(r.olympedia_id) || []; if (!v.includes(c)) v.push(c); wdata.set(r.olympedia_id, v); }
// country segment of World Athletics URL slugs, by country code, from the slugs in our data (e.g., USA -> united-states)
const CSLUG = new Map(); for (const p of P) if (p.slug.includes("/")) for (const c of p.countries) if (!CSLUG.has(c)) CSLUG.set(c, p.slug.split("/")[0]);
const slugify = s => s.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
const waName = n => { const p = n.trim().split(" "); return p.length > 1 ? p.slice(0, -1).join(" ") + " " + p[p.length - 1].toUpperCase() : n.toUpperCase(); };
const hand = new Map(fs.existsSync("../data/verification/hand_olympedia_links.csv") ? csv("../data/verification/hand_olympedia_links.csv").map(h => [h.olympedia_id, h.wa_aa_id]) : []);
const handSlug = new Map(fs.existsSync("../data/verification/hand_olympedia_links.csv") ? csv("../data/verification/hand_olympedia_links.csv").filter(h => h.wa_slug).map(h => [h.olympedia_id, h.wa_slug]) : []);   // exact WA URL slugs from hand lookups

function nameScore(o, p) {
  // Olympedia "Used name" separates given and family names with a bullet (e.g., "Carl•Lewis"); fall back to the last token
  const used = (o.used || o.name), parts = used.includes("•") ? used.split("•") : [used.split(" ").slice(0, -1).join(" "), used.split(" ").slice(-1)[0]];
  const og = norm(parts[0]), of = norm(parts[1]);
  const fam = Math.max(jw(of, p.fam), ...p.fam.split(" ").map(t => jw(of, t)), ...of.split(" ").map(t => jw(t, p.fam)));
  const swapped = Math.max(jw(og, p.fam), jw(of, p.given)) > 0.95 && Math.min(jw(og, p.fam), jw(of, p.given)) > 0.85 ? 0.97 : 0; // name order reversed
  let giv;
  if (!og || !p.given) giv = 0.9;
  else if (jw(og, p.given) > 0.9 || og.split(" ").some(t => p.given.split(" ").some(u => jw(t, u) > 0.92))) giv = 1;
  else if (og[0] === p.given[0]) giv = 0.85; else giv = 0.6;
  return Math.max(fam * (0.7 + 0.3 * giv), swapped);
}
const out = [], review = [];
for (const a of ath) {
  const b = bio.get(a.olympedia_id) || {}; const g = games.get(a.olympedia_id) || { years: new Set(), sex: "" };
  const o = { name: a.name, used: b.used_name || "", dob: dobOly(b.born), noc: a.noc, sex: b.sex ? (b.sex === "Female" ? "F" : "M") : g.sex };
  const yrs = [...g.years];
  const cands = [], dobConf = [];
  for (const p of P) {
    if (p.sex !== o.sex) continue;
    // best of the used name and the full name (which carries the formal given names, e.g. "Raymond" for "Ray")
    const s = Math.max(nameScore(o, p), b.full_name ? nameScore({ ...o, used: b.full_name }, p) : 0); if (s < 0.80) continue;
    const dc = dobCmp(o.dob, p.dob); if (dc === "different") { if (s >= 0.95) dobConf.push({ p, s }); continue; }
    const cc = [...p.countries].map(c => ctry(o.noc, c)).sort((x, y) => ["same", "compatible", "different"].indexOf(x) - ["same", "compatible", "different"].indexOf(y))[0];
    const near = [...p.years].some(y => yrs.some(z => Math.abs(y - z) <= 8));
    let rule = "";
    if (dc === "exact" && s >= 0.80) rule = "A";
    else if (dc === "year" && s >= 0.92 && cc !== "different") rule = "B";
    else if (dc === "missing" && s >= 0.96 && cc !== "different" && near) rule = "C";
    cands.push({ p, s, dc, cc, rule, near });
  }
  let link = null, basis = "", wdOnly = "", alt = "";
  const wd = wdata.get(a.olympedia_id) || [];                    // World Athletics codes recorded on Wikidata
  const wdPool = wd.filter(c => byCode.has(c));
  const rv = (p, note, extra = {}) => review.push({ ...a, born: b.born || "", wa_aa_id: p ? p.aa_id : "", wa_name: p ? p.name : "", wa_dob: p ? p.dob_raw : "",
    wa_country: p ? [...p.countries].join(" ") : "", score: "", dob: "", country: "", wikidata_wa: wd.join(" "), note, ...extra });
  if (hand.has(a.olympedia_id)) { const id = hand.get(a.olympedia_id); link = id ? (pool.get(id) || byCode.get(id.replace(/^0+/, "")) || null) : null;
    if (id && !link) wdOnly = id.replace(/^0+/, ""); basis = "hand verification"; }
  else if (wdPool.length === 1) { link = byCode.get(wdPool[0]); basis = "Wikidata"; }     // recorded link to an athlete in our data
  else if (wdPool.length > 1) { for (const c of wdPool) rv(byCode.get(c), "Wikidata lists several World Athletics profiles in our data"); }
  if (!link && !basis) for (const R of ["A", "B", "C"]) {
    const q = cands.filter(c => c.rule === R); if (!q.length) continue;
    q.sort((x, y) => y.s - x.s);
    if (q.length === 1 || q[0].s - q[1].s > 0.05) { link = q[0].p; basis = { A: "dob+name", B: "year+name+country", C: "name+country" }[R]; }
    else for (const c of q) review.push({ ...a, born: b.born || "", wa_aa_id: c.p.aa_id, wa_name: c.p.name, wa_dob: c.p.dob_raw, wa_country: [...c.p.countries].join(" "), score: c.s.toFixed(3), dob: c.dc, country: c.cc, wikidata_wa: wd.join(" "), note: "ambiguous: several candidates under rule " + R });
    break;
  }
  // a name-based link where Wikidata records a different World Athletics profile (not in our data): most likely the
  // same person holding two World Athletics profiles. Keep the link to our data (later championships are recorded
  // under it) and keep the other profile as an alternate to scrape; list the case for review.
  if (link && basis !== "Wikidata" && basis !== "hand verification" && wd.length && !wd.includes(link.aa_id.replace(/^0+/, ""))) {
    alt = wd.join(" "); rv(link, "name match disagrees with Wikidata (possible duplicate World Athletics profile)", { score: basis }); }
  // no athlete in our data: use the World Athletics profile recorded on Wikidata (the athlete never ran at another
  // championship in our data, but has a World Athletics profile with their season's bests)
  if (!link && !basis && wd.length === 1) { wdOnly = wd[0]; basis = "Wikidata (no other championship)"; }
  if (!link && !basis && wd.length > 1) { rv(null, "Wikidata lists several World Athletics profiles"); }
  // checks on links: birth dates should agree between Olympedia and the linked World Athletics profile
  if (link && basis !== "hand verification" && dobCmp(o.dob, link.dob) === "different") rv(link, "birth dates differ between Olympedia and the linked profile", { score: basis, dob: "different" });
  // athletes with no link at all: plausible candidates that no rule accepted, and strong name matches whose birth
  // dates disagree
  if (!basis) {
    for (const c of cands.filter(c => !c.rule && c.s >= 0.90 && c.near)) rv(c.p, "not linked: near miss", { score: c.s.toFixed(3), dob: c.dc, country: c.cc });
    for (const c of dobConf) rv(c.p, "not linked: strong name match but birth dates differ", { score: c.s.toFixed(3), dob: "different" });
  }
  // athletes linked only to a Wikidata profile outside our data although an athlete in our data matches on name and
  // exact birth date: possible duplicate World Athletics profile
  if (basis === "Wikidata (no other championship)") for (const c of cands.filter(c => c.dc === "exact" && c.s >= 0.90))
    rv(c.p, "Wikidata profile is outside our data, but an athlete in our data matches on name and birth date (possible duplicate profile)", { score: c.s.toFixed(3), dob: c.dc, country: c.cc });
  // World Athletics style birth date for the results files (e.g., "27 AUG 1954"); Olympedia's where unlinked
  const M3 = ["", "JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];
  const odob = o.dob ? (o.dob.d ? `${o.dob.d} ${M3[o.dob.m]} ${o.dob.y}` : `${o.dob.y}`) : "";
  const wdob = link && link.dob ? (link.dob.d ? `${link.dob.d} ${M3[link.dob.m]} ${link.dob.y}` : `${link.dob.y}`) : "";
  // for a profile known only from Wikidata, the World Athletics URL slug is built as "<country>/<name>-<code>"
  // (the code identifies the profile; the slug is checked with one test request before any profile scraping)
  const wslug = wdOnly ? (handSlug.get(a.olympedia_id) || `${(CSLUG.get(a.noc) || "x")}/${slugify(a.name)}-${wdOnly}`) : "";
  out.push({ olympedia_id: a.olympedia_id, olympedia_name: a.name, noc: a.noc, born: b.born || "", olympedia_dob_raw: odob,
             wa_aa_id: link ? link.aa_id : wdOnly, wa_id: link ? link.wa_id : "", wa_slug: link ? link.slug : wslug,
             wa_name: link ? link.name : (wdOnly ? waName(b.used_name ? b.used_name.replace("•", " ") : a.name) : ""),
             wa_dob_raw: link ? (wdob || odob) : (wdOnly ? odob : ""), wa_country: link ? [...link.countries].join(" ") : "",
             match_basis: basis, wikidata_wa: wd.join(" "), alt_wa: alt });
}
const esc = v => /[",\n]/.test(String(v ?? "")) ? '"' + String(v).replace(/"/g, '""') + '"' : String(v ?? "");
const w = (f, rows) => { if (!rows.length) { fs.writeFileSync(f, ""); return; } const k = Object.keys(rows[0]); fs.writeFileSync(f, [k.join(","), ...rows.map(r => k.map(x => esc(r[x])).join(","))].join("\n") + "\n"); };
w("../data/clean/olympedia_wa_links.csv", out);
w("../data/verification/olympedia_link_review.csv", review);
const cnt = {}; for (const r of out) cnt[r.match_basis || "not linked"] = (cnt[r.match_basis || "not linked"] || 0) + 1;
console.log("Olympedia athletes:", out.length, cnt, "; review rows:", review.length, "(athletes:", new Set(review.map(r => r.olympedia_id)).size + ")");
