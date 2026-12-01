// Extract stated round-progression rules from Wikipedia event pages (fetched by 05_fetch_wikipedia.js), e.g.
//   "Qualification rule: The first five finishers in each heat (Q) plus the next nine fastest overall runners (q)
//    advanced to the semifinals."
// For each round-level section (Round 1 / Heats / Quarterfinals / Round 2 / Semifinals / Preliminary) we take the
// prose before the results table, find the sentence that states the rule, and parse k (automatic places per heat)
// and q (time qualifiers). Output: data/clean/rules_wikipedia_text.csv (year,type,sex,disc,round,wk,wq,wtext,file)
const fs=require("fs"),path=require("path");
const DIR="../data/raw/wikipedia";
const W={one:1,two:2,three:3,four:4,five:5,six:6,seven:7,eight:8,nine:9,ten:10,eleven:11,twelve:12,thirteen:13,
  fourteen:14,fifteen:15,sixteen:16,eighteen:18,twenty:20};
const NUM="(\\d+|"+Object.keys(W).join("|")+")"; const num=s=>/^\d+$/.test(s)?+s:W[s.toLowerCase()];
const roundOf=h=>/^(Round 1|Round one|Heats|First round|Qualifying heats|Qualification round)\b/i.test(h)?"H":
  /^(Quarter|Round 2|Second round)/i.test(h)?"QF":/^Semi/i.test(h)?"SF":/^Prelim/i.test(h)?"P":null;
const clean=s=>s.replace(/<[^>]+>/g," ").replace(/&#91;.*?&#93;/g," ").replace(/&#160;|&nbsp;/g," ")
  .replace(/&amp;/g,"&").replace(/\(\s*Q\s*\)/g,"(Q)").replace(/\(\s*q\s*\)/g,"(q)").replace(/\s+/g," ").trim();
function parseRule(s){
  let k=s.match(new RegExp("\\b(?:first|top|best)\\s+"+NUM+"\\b","i"));
  if(!k&&/\bthe first (athlete|runner|finisher|placed)\b/i.test(s)) k=[null,"1"];
  let q=s.match(new RegExp("\\b"+NUM+"\\s+(?:\\([^)]*\\)\\s*)?(?:next\\s+|other\\s+|more\\s+|overall\\s+)*(?:fastest|best|quickest)","i"))||
        s.match(new RegExp("\\b(?:fastest|quickest)\\s+(?:non-automatic\\s+)?(?:qualifiers\\s+|losers\\s+|times\\s+)?"+NUM+"\\b","i"));
  const mentionsTime=/fastest|quickest|on time|best times/i.test(s)||/\(q\)/.test(s);  // "(q)" is case-sensitive
  let wq=q?num(q[1]):(mentionsTime?null:0);
  if(!q&&/the fastest loser|one fastest loser|next (overall )?fastest\b|the fastest time\b/i.test(s)) wq=1;
  return {wk:k?num(k[1]):null,wq};
}
const out=[];
for(const f of fs.readdirSync(DIR).filter(f=>f.endsWith(".json"))){
  const [y,type,sex,...d]=f.replace(".json","").split("_"); const disc=d.join("_");
  let j; try{j=JSON.parse(fs.readFileSync(path.join(DIR,f),"utf8"))}catch(e){continue}
  const html=j&&j.parse?(j.parse.text["*"]||j.parse.text):(j&&j.html); if(!html||typeof html!=="string") continue;
  const secs=html.split(/<h[2-4][^>]*>/).slice(1);
  for(const s of secs){
    const head=clean(s.split(/<\/h[2-4]>/)[0]).replace(/\s*\[ edit.*$/,"");
    const r=roundOf(head); if(!r) continue;
    const pre=clean(s.split(/<table/)[0]);
    const sent=(pre.match(/[^.]*?(\(Q\)|qualif|advance|progress)[^.]*\./gi)||[]).find(t=>/first|top|fastest|\(Q\)/i.test(t)&&new RegExp(NUM,"i").test(t));
    if(!sent) continue;
    const p=parseRule(sent);
    out.push({year:+y,type,sex,disc,round:r,wk:p.wk??"",wq:p.wq??"",wtext:sent.trim(),file:f});
  }
}
// keep the first statement per round (sub-sections such as "Heat 1" are not round-level and are skipped above)
const seen=new Set(), res=out.filter(o=>{const k=[o.year,o.type,o.sex,o.disc,o.round].join("|");if(seen.has(k))return false;seen.add(k);return true;});
const esc=s=>/[",\n]/.test(String(s))?`"${String(s).replace(/"/g,'""')}"`:s;
const keys=["year","type","sex","disc","round","wk","wq","wtext","file"];
fs.writeFileSync("../data/clean/rules_wikipedia_text.csv",[keys.join(","),...res.map(o=>keys.map(k=>esc(o[k])).join(","))].join("\n")+"\n");
console.log(res.length,"round rule statements;",res.filter(o=>o.wk===""||o.wq==="").length,"partly unparsed");
