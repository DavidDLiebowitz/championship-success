// Wikidata crosswalk from Olympedia athlete IDs (property P8286) to World Athletics athlete IDs (P1146).
// One query to the public Wikidata Query Service; no World Athletics pages are requested. Used by
// 23_link_olympedia_wa.js as a recorded (not fuzzy) link, and as a check on the name-based matches.
// Output: data/clean/wikidata_olympedia_wa.csv (olympedia_id, wa_code, item, label)
// Note: Wikidata's World Athletics ID is the code in the profile URL (e.g., "14208194"), which is the same as the
// numeric tail of World Athletics' URL slug (our aa_id, sometimes with a leading zero).
const fs = require("fs");
const UA = "championship-success-research/1.0 (academic research; contact via project repository)";
const q = `SELECT ?item ?itemLabel ?oly ?wa WHERE { ?item wdt:P8286 ?oly ; wdt:P1146 ?wa .
  SERVICE wikibase:label { bd:serviceParam wikibase:language "en". } }`;
(async () => {
  const r = await fetch("https://query.wikidata.org/sparql?format=json&query=" + encodeURIComponent(q),
    { headers: { "user-agent": UA, accept: "application/sparql-results+json" } });
  if (!r.ok) { console.log("HTTP", r.status, (await r.text()).slice(0, 300)); process.exit(1); }
  const j = await r.json();
  const esc = v => /[",\n]/.test(String(v)) ? '"' + String(v).replace(/"/g, '""') + '"' : String(v);
  const rows = j.results.bindings.map(b => [b.oly.value, b.wa.value, b.item.value.split("/").pop(), b.itemLabel ? b.itemLabel.value : ""]);
  fs.writeFileSync("../data/clean/wikidata_olympedia_wa.csv", "olympedia_id,wa_code,item,label\n" + rows.map(r => r.map(esc).join(",")).join("\n") + "\n");
  console.log("pairs:", rows.length);
})();
