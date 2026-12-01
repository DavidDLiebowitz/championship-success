// Fetch World Athletics official result PDFs (which report times to the thousandth, e.g. "13.12 (.113)") for rounds
// with ties at the qualifying cutoff, from WA's public media server. File names follow WA's pattern
// competitiondocuments/pdf/<competition id>/AT-<event>-<M|W>-<round>----.RS<n>.pdf; the latest RS version found is kept.
// Polite: one request at a time, about a second apart, with an identifying user agent. No WA site pages are requested.
// Input: data/verification/tie_resolutions.csv (cells listed in CELLS below); output: data/raw/wa_pdfs/<cell>.pdf
const fs = require("fs"), path = require("path");
const UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) research-scraper";
const OUT = "../data/raw/wa_pdfs"; fs.mkdirSync(OUT, { recursive: true });
const sleep = ms => new Promise(r => setTimeout(r, ms));
// 2007-2017: WA media folder numbers (not competition ids), confirmed from links the user found.
// Round codes vary: heats "h"/"H", semi-finals "sf"; PDFs from before 2011 print no thousandths.
const COMP = { "2007_WC": 3653, "2009_WC": 3658, "2011_WC": 4147, "2013_WC": 4873, "2015_WC": 4875, "2017_WC": 5151, "2019_WC": 6033 /* WA media folder for Doha 2019 (competition id 7125365) */,
               "2021_OG": 7132391, "2022_WC": 7137279, "2023_WC": 7138987, "2025_WC": 7190593 };
const EV = { "100m": "100", "200": "200", "400": "400", "800": "800", "1500": "1500", "100H": "100H", "110H": "110H", "400H": "400H", "3000SC": "3000SC" };
const RD = { H: ["h"], QF: ["qf", "h2"], SF: ["sf", "s"] };
const cells = process.argv.slice(2);   // e.g. 2022_WC_F_100H_H
(async () => {
  for (const cell of cells) {
    const [y, t, s, d, r] = cell.split("_"); const id = COMP[`${y}_${t}`];
    if (!id) { console.log(cell, "no competition id"); continue; }
    const f = path.join(OUT, cell + ".pdf"); if (fs.existsSync(f)) { console.log(cell, "cached"); continue; }
    let got = null;
    for (const rc of RD[r]) {
      for (let n = 1; n <= 9; n++) {
        const u = `https://media.aws.iaaf.org/competitiondocuments/pdf/${id}/AT-${EV[d]}-${s === "F" ? "W" : "M"}-${rc}----.RS${n}.pdf`;
        let st = 0; try { const res = await fetch(u, { headers: { "user-agent": UA } }); st = res.status;
          if (res.ok) { const b = Buffer.from(await res.arrayBuffer()); if (b.slice(0, 4).toString() === "%PDF") got = { u, b }; } } catch (e) {}
        await sleep(1000);
        if (st === 403 && got) break;          // past the last version
      }
      if (got) break;
    }
    if (got) { fs.writeFileSync(f, got.b); console.log(cell, "->", got.u); } else console.log(cell, "not found");
  }
})();
