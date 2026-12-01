// Cross-check of the 1984-1992 Olympic times near the cutoff (Olympedia results) against the official reports in the
// LA84 digital library, using CONTENTdm's page-text API (no PDF downloads; plain user agent; >= 3 s between requests).
// Input: a CSV of target athletes (cell, name, sec, cutoff, x_pct, D) within the bandwidth in the primary sample.
// For each round: search the official report of that year for two of the athletes' family names, fetch the matching
// page(s), and record the text around each athlete's name. Output: data/verification/la84_crosscheck_1984_92.csv
// (cell, name, our time, report pointer and title, the text snippet). Times are compared by hand afterwards.
const fs = require("fs");
const [, , targetsFile] = process.argv;
const UA = "academic-research-script";
const BASE = "https://digital.la84.org/digital/bl/dmwebservices/index.php?q=";
const sleep = ms => new Promise(r => setTimeout(r, ms));
let nreq = 0;
async function getJSON(q) {
  for (let i = 0; i < 3; i++) {
    nreq++; await sleep(3000);
    try { const r = await fetch(BASE + q, { headers: { "user-agent": UA } }); const t = await r.text(); if (t.trim()) return JSON.parse(t); } catch (e) {}
  }
  return null;
}
const csv = f => { const L = fs.readFileSync(f, "utf8").trim().split(/\r?\n/); const h = L[0].split(",");
  return L.slice(1).map(l => Object.fromEntries(l.split(",").map((v, i) => [h[i], v]))); };
const fam = n => n.split(" ").filter(t => t.length > 1 && t === t.toUpperCase()).join(" ").normalize("NFD").replace(/[̀-ͯ]/g, "");
const fmt = s => { s = +s; if (s < 60) return s.toFixed(2); const m = Math.floor(s / 60), r = s - 60 * m; return `${m}:${r.toFixed(2).padStart(5, "0")}`; };
(async () => {
  const T = csv(targetsFile), out = [];
  const cells = [...new Set(T.map(t => t.cell))];
  for (const cell of cells) {
    const yr = cell.slice(0, 4), A = T.filter(t => t.cell === cell);
    const names = A.map(a => fam(a.name).split(" ").slice(-1)[0]).slice(0, 2);
    const j = await getJSON(`dmQuery/p17103coll8/CISOSEARCHALL^${encodeURIComponent(names.join(" ")).replace(/%20/g, "+")}^all^and/title/title/40/1/0/0/0/0/json`);
    const pages = (j && j.records || []).filter(r => r.title.includes(yr)).slice(0, 2);
    if (!pages.length) { for (const a of A) out.push({ cell, name: a.name, our: fmt(a.sec), pointer: "", title: "no page found for: " + names.join(" "), snippet: "" }); continue; }
    for (const p of pages) {
      const it = await getJSON(`dmGetItemInfo/p17103coll8/${p.pointer}/json`);
      const txt = (it && typeof it.full === "string" ? it.full : "").replace(/\s+/g, " ");
      for (const a of A) {
        const f = fam(a.name).split(" ").slice(-1)[0]; const re = new RegExp(f.replace(/[^A-Za-z]/g, "."), "i"); const k = txt.search(re);
        out.push({ cell, name: a.name, our: fmt(a.sec), pointer: p.pointer, title: p.title, snippet: k >= 0 ? txt.slice(Math.max(0, k - 40), k + 120) : "(name not on this page)" });
      }
    }
  }
  const esc = v => `"${String(v).replace(/"/g, '""')}"`;
  fs.writeFileSync("../data/verification/la84_crosscheck_1984_92.csv",
    "cell,name,our_time,pointer,title,snippet\n" + out.map(o => [o.cell, o.name, o.our, o.pointer, o.title, o.snippet].map(esc).join(",")).join("\n") + "\n");
  console.log("rounds:", cells.length, "rows:", out.length, "requests:", nreq);
})();
