// Olympedia athlete pages for the athletes in the 1984-1992 Olympic results (data/clean/olympedia_athletes.csv),
// for their dates of birth and full names, used to link them to World Athletics identifiers (23_link_olympedia_wa.R)
// and for age covariates. Polite: one request every 2.5 s, cached in data/raw/olympedia/athletes/.
// Output: data/clean/olympedia_athlete_bio.csv (olympedia_id, full_name, used_name, sex, born, noc_list)
const fs = require("fs"), path = require("path");
const DIR = "../data/raw/olympedia/athletes"; fs.mkdirSync(DIR, { recursive: true });
const UA = "Mozilla/5.0 (academic research; championship-success project)";
const sleep = ms => new Promise(r => setTimeout(r, ms));
const strip = s => s.replace(/<[^>]+>/g, " ").replace(/&nbsp;/g, " ").replace(/&#39;/g, "'").replace(/&amp;/g, "&").replace(/\s+/g, " ").trim();
const ids = fs.readFileSync("../data/clean/olympedia_athletes.csv", "utf8").trim().split(/\r?\n/).slice(1).map(l => l.split(",")[0]);
(async () => {
  let fetched = 0;
  for (const id of ids) {
    const f = path.join(DIR, id + ".html"); if (fs.existsSync(f)) continue;
    for (let i = 0; i < 4; i++) {
      try { const r = await fetch(`https://www.olympedia.org/athletes/${id}`, { headers: { "user-agent": UA } });
        if (r.ok) { fs.writeFileSync(f, await r.text()); break; } if (r.status === 404) break; } catch (e) {}
      await sleep(15000 * (i + 1));
    }
    fetched++; if (fetched % 100 === 0) console.log(new Date().toISOString(), fetched, "/", ids.length);
    await sleep(2500);
  }
  const rows = [];
  for (const id of ids) {
    const f = path.join(DIR, id + ".html"); if (!fs.existsSync(f)) continue;
    const h = fs.readFileSync(f, "utf8"); const bio = {};
    for (const m of h.matchAll(/<tr><th>([^<]+)<\/th><td>([\s\S]*?)<\/td><\/tr>/g)) bio[m[1].trim()] = strip(m[2]);
    rows.push({ olympedia_id: id, full_name: bio["Full name"] || "", used_name: bio["Used name"] || "", sex: bio["Sex"] || "",
                born: bio["Born"] || "", noc: bio["NOC"] || "" });
  }
  const esc = v => /[",\n]/.test(String(v)) ? '"' + String(v).replace(/"/g, '""') + '"' : String(v);
  const k = ["olympedia_id", "full_name", "used_name", "sex", "born", "noc"];
  fs.writeFileSync("../data/clean/olympedia_athlete_bio.csv", [k.join(","), ...rows.map(o => k.map(x => esc(o[x])).join(","))].join("\n") + "\n");
  console.log("athlete pages:", rows.length, "of", ids.length);
})();
