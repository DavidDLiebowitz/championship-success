// Parse raw championship JSON into a long athlete-by-round CSV; infer advancement, AQ vs q.
const fs=require("fs");
const d="../data/raw/championships/";
const ROUNDORD={"Preliminary Round - Heat":0,"Round 1 - Heat":1,"Quarterfinal - Heat":2,"Semifinal - Heat":3,"Final":4};
const ABBR={"Preliminary Round - Heat":"P","Round 1 - Heat":"H","Quarterfinal - Heat":"QF","Semifinal - Heat":"SF","Final":"F"};
const DISC={"100 Metres":"100m","200 Metres":"200","400 Metres":"400","800 Metres":"800","1500 Metres":"1500","3000 Metres":"3000","5000 Metres":"5000","10,000 Metres":"10000","100 Metres Hurdles":"100H","110 Metres Hurdles":"110H","400 Metres Hurdles":"400H","3000 Metres Steeplechase":"3000SC"};
function toSec(m){ if(!m) return null; m=String(m).replace(/[^0-9:.]/g,""); if(!/\d/.test(m)) return null;
  const p=m.split(":").map(Number); if(p.some(isNaN)) return null; return p.reduce((a,b)=>a*60+b,0);}
const MON={JAN:"01",FEB:"02",MAR:"03",APR:"04",MAY:"05",JUN:"06",JUL:"07",AUG:"08",SEP:"09",OCT:"10",NOV:"11",DEC:"12"};
function dmy(s){ if(!s) return ""; const p=s.trim().split(" "); if(p.length==3) return `${p[0].padStart(2,"0")}-${MON[p[1]]}-${p[2]}`; if(p.length==1&&/^\d{4}$/.test(p[0])) return `XX-XX-${p[0]}`; return s;}
function iso2dmy(s){ if(!s) return ""; const [y,m,dd]=s.split("-"); return `${dd}-${m}-${y}`;}
function fmtMark(sec){ if(sec==null) return ""; const h=Math.floor(sec/3600), mi=Math.floor((sec%3600)/60), s=sec%60;
  return `${String(h).padStart(2,"0")}:${String(mi).padStart(2,"0")}:${s.toFixed(2).padStart(5,"0").replace(".",":")}`;}
const akey=c=>c.urlSlug||("iaaf"+c.iaafId)||c.name;
const rows=[], log=[];
// World Athletics results, plus the 1984-1992 Olympic Games built from Olympedia (22_build_olympedia_results.js) in
// the same structure, since World Athletics does not hold round-by-round results for those Games
const d2="../data/raw/championships_olympedia/";
const files=[...fs.readdirSync(d).map(f=>d+f), ...(fs.existsSync(d2)?fs.readdirSync(d2).map(f=>d2+f):[])].sort((a,b)=>a.split("/").pop().localeCompare(b.split("/").pop()));
for(const fp of files){
  const j=JSON.parse(fs.readFileSync(fp)); if(!j) continue;
  const c=j.competition;
  for(const e of j.data){
    const m=e.event.match(/^(Men's|Women's) (.*)$/); const disc=DISC[m[2]]; const sex=m[1]=="Men's"?"M":"F";
    if(disc==="3000" && sex==="M") continue;
    const races=e.races.filter(r=>r.race in ROUNDORD);
    const rounds=[...new Set(races.map(r=>ROUNDORD[r.race]))].sort();
    // athlete ids present in each round
    const present={}; for(const r of races){ const k=ROUNDORD[r.race]; present[k]=present[k]||new Set(); for(const x of r.results) if(x.competitor) present[k].add(akey(x.competitor));}
    for(let ri=0;ri<rounds.length;ri++){
      const R=rounds[ri], next=rounds[ri+1]; const heats=races.filter(r=>ROUNDORD[r.race]===R);
      const recs=[];
      for(const h of heats){ for(const x of h.results){ if(!x.competitor) continue;
        const pl=parseInt(String(x.place).replace(/\D/g,"")); const sec=toSec(x.mark);
        const adv = next!==undefined ? present[next].has(akey(x.competitor)) : null;
        recs.push({h,x,pl:isNaN(pl)?null:pl,sec,adv,heat:h.raceNumber||1,date:h.date}); }}
      // infer automatic places k: largest k such that in every heat with >=k placed finishers, places 1..k all advanced
      let k=0;
      if(next!==undefined && heats.length>1){
        // choose the number of automatic places k that best rationalizes observed advancement under the
        // rule "first k in each heat (Q) + fastest losers (q)". Violations: (a) placed <= k but did not
        // advance; (b) placed > k, did not advance, yet faster than the slowest implied q. Ties -> larger k.
        let best=Infinity;
        for(let kk=1;kk<=10;kk++){
          const placed=recs.filter(r=>r.pl!=null);
          if(!heats.some(h=>placed.filter(r=>r.h===h).length>kk)) break;
          const va=placed.filter(r=>r.pl<=kk && !r.adv).length;
          const S=placed.filter(r=>r.pl>kk && r.adv && r.sec!=null), N=placed.filter(r=>r.pl>kk && !r.adv && r.sec!=null);
          let vb=0; if(S.length){ const slow=Math.max(...S.map(r=>r.sec)); vb=N.filter(r=>r.sec<slow).length; }
          const sc=va+vb; if(sc<=best){best=sc;k=kk;}
        }
      } else if(next!==undefined) { // single heat -> purely placing
        k=recs.filter(r=>r.adv).length; }
      // number of time-qualifier slots
      const nonauto=recs.filter(r=>!(r.pl!=null&&r.pl<=k));
      const nq=nonauto.filter(r=>r.adv).length;
      for(const r of recs){
        let qual="";
        if(next===undefined) qual="";
        else if(r.adv && r.pl!=null && r.pl<=k) qual="AQ";
        else if(r.adv) qual="q";
        rows.push({wa_id:r.x.competitor.iaafId||"", aa_id:(r.x.competitor.urlSlug||"").split("-").pop(), slug:r.x.competitor.urlSlug||"",
          name:r.x.competitor.name, dob:dmy(r.x.competitor.birthDate), sex, country:r.x.nationality, discipline:disc,
          comp_type:c.type, comp_year:c.year, competition:c.name, comp_start:iso2dmy(c.startDate), date:r.date?iso2dmy(r.date):"",
          round:ABBR[r.h.race], round_ord:R, next_round:next!==undefined?ABBR[races.find(z=>ROUNDORD[z.race]===next).race]:"",
          is_last_before_final: next===4?1:0, n_heats:heats.length, heat:r.heat, place:r.pl??"", mark_raw:r.x.mark, mark:fmtMark(r.sec), sec:r.sec??"",
          wind:r.x.wind??"", advanced: r.adv===null?"":(r.adv?1:0), qual, k_auto:k, n_timeq:nq, remark:r.x.remark||""});
      }
      log.push([c.year,c.type,disc,sex,ABBR[heats[0].race],heats.length,k,nq].join(","));
    }
  }
}
const cols=Object.keys(rows[0]);
const esc=v=>{v=String(v??"");return /[",\n]/.test(v)?'"'+v.replace(/"/g,'""')+'"':v;};
fs.writeFileSync("../data/clean/championship_results.csv",[cols.join(","),...rows.map(r=>cols.map(c=>esc(r[c])).join(","))].join("\n"));
fs.writeFileSync("../data/clean/round_rules.csv","year,type,disc,sex,round,n_heats,k_auto,n_timeq\n"+log.join("\n"));
// athlete slugs for profile scraping
const sl=new Map(); for(const r of rows) if(r.slug && /^\d+$/.test(r.aa_id)) sl.set(r.aa_id,r.slug);   // World Athletics identifiers only
fs.writeFileSync("../data/clean/athlete_slugs.csv","aa_id,slug\n"+[...sl].map(([a,s])=>a+","+s).join("\n"));
console.log(rows.length,"rows;",sl.size,"athletes");
