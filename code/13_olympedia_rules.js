// Olympedia (olympedia.org): round-level "Format" statements (e.g., "Top 2 in each heat and next 6 fastest
// advanced to the semi-finals.") and per-athlete Q/q marks for Olympic running events, 1984-2021.
// Raw pages cached in data/raw/olympedia/; polite rate (one request every 2.5 s).
// Output: data/clean/rules_olympedia.csv
//   year,sex,disc,round,ok,oq,o_nQ,o_nq,o_nheats,format,url
const fs=require("fs"),path=require("path");
const RAW="../data/raw/olympedia"; fs.mkdirSync(RAW,{recursive:true});
const UA="Mozilla/5.0 (academic research; championship-success project)";
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const ED={1984:21,1988:22,1992:23,1996:24,2000:25,2004:26,2008:53,2012:54,2016:59,2021:61};
const EV=[[/^100 metres, /,"100m"],[/^200 metres, /,"200"],[/^400 metres, /,"400"],[/^800 metres, /,"800"],
 [/^1,500 metres, /,"1500"],[/^5,000 metres, /,"5000"],[/^3,000 metres, Women/,"3000"],[/^10,000 metres, /,"10000"],[/^100 (\/ 80 )?metres Hurdles/,"100H"],
 [/^110 metres Hurdles, /,"110H"],[/^400 metres Hurdles, /,"400H"],[/^(Steeplechase|3,000 metres Steeplechase)/,"3000SC"]];
const W={one:1,two:2,three:3,four:4,five:5,six:6,seven:7,eight:8,nine:9,ten:10,eleven:11,twelve:12};
const NUM="(\\d+|"+Object.keys(W).join("|")+")"; const num=s=>/^\d+$/.test(s)?+s:W[s.toLowerCase()];
async function get(url,file){
  const f=path.join(RAW,file); if(fs.existsSync(f)) return fs.readFileSync(f,"utf8");
  for(let i=0;i<4;i++){try{const r=await fetch(url,{headers:{"user-agent":UA}}); if(r.ok){const t=await r.text(); fs.writeFileSync(f,t); await sleep(2500); return t;}}catch(e){} await sleep(15000*(i+1));}
  throw new Error("failed "+url);
}
const roundOf=h=>/^Preliminary/i.test(h)?"P":/^(Round One|Heats|First Round)/i.test(h)?"H":
  /^(Round Two|Quarter)/i.test(h)?"QF":/^Semi/i.test(h)?"SF":/^Final/i.test(h)?"F":/^Repechage/i.test(h)?"R":null;
function parseFormat(s){
  const k=s.match(new RegExp("\\b(?:top|first|best)\\s+"+NUM+"\\b","i"));
  // "next 3 fastest", "3 next fastest", and (1992 women's 3000 m) "next fastest 3"
  const q=s.match(new RegExp("\\b(?:next\\s+)?"+NUM+"\\s+(?:next\\s+)?(?:fastest|best|quickest)","i"))||
          s.match(new RegExp("\\bnext\\s+(?:fastest|best|quickest)\\s+"+NUM+"\\b","i"));
  const q1=/next fastest|fastest loser|fastest non-qualifier/i.test(s)&&!q;
  return {ok:k?num(k[1]):(/^Winner/i.test(s)?1:""), oq:q?num(q[1]):(q1?1:(/fastest|time/i.test(s)?"":0))};
}
(async()=>{
  const rows=[], dqs=[];
  for(const [y,ed] of Object.entries(ED)){
    const idx=await get(`https://www.olympedia.org/editions/${ed}/sports/ATH`,`ed${ed}_ATH.html`);
    const links=[...idx.matchAll(/href="\/results\/(\d+)">([^<]+)</g)];
    for(const [,id,name] of links){
      const ev=EV.find(([re])=>re.test(name)); if(!ev) continue;
      const sex=/Women$/.test(name)?"F":"M";
      const html=await get(`https://www.olympedia.org/results/${id}`,`res${id}.html`);
      const parts=html.split(/<h2>/).slice(1);
      for(const p of parts){
        const head=p.split("</h2>")[0].trim(); const r=roundOf(head); if(!r||r==="F") continue;
        const fm=p.match(/<th>Format<\/th><td>(?:<i>)?([^<]*)/); const format=fm?fm[1].trim():"";
        const pf=parseFormat(format);
        // Q/q marks in the round's overall table (first table after the biodata table)
        const tb=(p.split('<table class="table table-striped">')[1]||"").split("</table>")[0];
        // marks are <abbrev title="Qualified">Q</abbrev> / <abbrev title="Qualified (conditionally)">q</abbrev>
        const marks=[...tb.matchAll(/<abbrev title="Qualified[^"]*">(Q|q)<\/abbrev>/g)].map(m=>m[1]);
        const nheats=(p.match(/<h3>Heat #\d+/g)||[]).length;
        // disqualified athletes: heat tables keep the original time in brackets, e.g. "DQ | 3 | Yekaterina Volkova |
        // RUS | [9:23.06] | Q"
        for(const hp of p.split(/<h3>Heat #/).slice(1)){
          const hn=+hp.match(/^(\d+)/)[1]; const tbl=((hp.split('<table class="table table-striped">')[1]||"").split("</table>")[0]);  // results table (a biodata table with the start time comes first)
          for(const tr of tbl.split(/<tr[^>]*>/).slice(1)){
            const cells=tr.split(/<\/td>/).map(c=>c.replace(/<[^>]+>/g," ").replace(/\s+/g," ").trim());
            if(!/^DQ$/.test(cells[0]||"")) continue;
            const t=tr.replace(/<[^>]+>/g," ").match(/\[(\d{1,2}:\d{2}\.\d{2}|\d{1,2}\.\d{2})\]/); if(!t) continue;
            const nm=(tr.match(/href="\/athletes\/\d+">([^<]+)</)||[])[1]||"";
            const mk=(tr.match(/<abbrev title="Qualified[^"]*">(Q|q)<\/abbrev>/)||[])[1]||"";
            const note=(tr.match(/class="footnote" href="#" title="([^"]*)"/)||[])[1]||"";
            dqs.push({year:+y,sex,disc:ev[1],round:r,heat:hn,name:nm,mark:t[1],qual:mk,note});
          }
        }
        rows.push({year:+y,sex,disc:ev[1],round:r,ok:pf.ok,oq:pf.oq,o_nQ:marks.filter(m=>m==="Q").length,
          o_nq:marks.filter(m=>m==="q").length,o_nheats:nheats,format,url:`https://www.olympedia.org/results/${id}`});
      }
    }
    console.log(y,"done",rows.length);
  }
  const esc=s=>/[",\n]/.test(String(s))?`"${String(s).replace(/"/g,'""')}"`:s;
  const keys=["year","sex","disc","round","ok","oq","o_nQ","o_nq","o_nheats","format","url"];
  fs.writeFileSync("../data/clean/rules_olympedia.csv",[keys.join(","),...rows.map(o=>keys.map(k=>esc(o[k])).join(","))].join("\n")+"\n");
  console.log(rows.length,"Olympic round rows;",rows.filter(r=>r.ok===""||r.oq==="").length,"formats partly unparsed");
  const seen=new Set(), dd=dqs.filter(o=>{const k=JSON.stringify(o);if(seen.has(k))return false;seen.add(k);return true;});
  const dk=["year","sex","disc","round","heat","name","mark","qual","note"];
  fs.writeFileSync("../data/clean/olympedia_dq_marks.csv",[dk.join(","),...dd.map(o=>dk.map(k=>esc(o[k])).join(","))].join("\n")+"\n");
  console.log(dd.length,"disqualified athletes with original marks");
})();
