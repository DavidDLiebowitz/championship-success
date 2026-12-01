// Scrape athlete profiles: basic data, season-best progressions (all disciplines), active years,
// and major-championship appearances. Only research-relevant fields are retained (no contact data).
const fs=require("fs"),path=require("path");
const UA="Mozilla/5.0 (Windows NT 10.0; Win64; x64) research-scraper";
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const nd=h=>JSON.parse(h.split('__NEXT_DATA__" type="application/json">')[1].split("</script>")[0]);
const OUT="../data/raw/profiles"; fs.mkdirSync(OUT,{recursive:true});
let list=fs.readFileSync("../data/clean/athlete_slugs.csv","utf8").trim().split(/\r?\n/).slice(1).map(l=>l.split(","));
// Second World Athletics profiles of athletes who hold two (from Wikidata; see 23_link_olympedia_wa.js)
const EXTRA="../data/clean/extra_profile_slugs.csv";
if(fs.existsSync(EXTRA)) list=list.concat(fs.readFileSync(EXTRA,"utf8").trim().split(/\r?\n/).slice(1).map(l=>l.split(",")));
// Priority order: athletes in data/raw/primary_ids.txt in the order listed there (primary sample, then first heats of
// earlier rounds), then everyone else. The list is optional (one athlete identifier per line); without it, the
// profiles are requested in file order.
const PRIM="../data/raw/primary_ids.txt";
const primOrder=fs.existsSync(PRIM)?fs.readFileSync(PRIM,"utf8").split(/\r?\n/).filter(Boolean):[];
const rank=new Map(primOrder.map((id,i)=>[id,i]));
list=[...list.filter(x=>rank.has(x[0])).sort((a,b)=>rank.get(a[0])-rank.get(b[0])),...list.filter(x=>!rank.has(x[0]))];
// Pace between requests: base delay (ms, override with PACE_MS) plus up to 4 s of random jitter.
const PACE=+(process.env.PACE_MS||12000);
async function get(url){
  // Polite fetching: short backoff, then long cooldowns if the site throttles (HTTP 202 challenge). Never bypasses it.
  for(let cool=0;cool<6;cool++){
    for(let i=0;i<4;i++){try{const r=await fetch(url,{headers:{"user-agent":UA}});if(r.status==404)return null;const t=await r.text();if(r.ok&&t.length>5000)return t;
      // A server error page (not a throttle challenge) for this athlete after two tries: record it and move on.
      if(r.status>=500&&t.includes("__NEXT_DATA__")&&i>=1)return "ERR"+r.status;}catch(e){} await sleep(20000*(i+1));}
    console.log(new Date().toISOString(),"throttled; cooling down 60 min",cool+1); await sleep(60*60*1000);
  }
  throw new Error("blocked "+url);}
async function one([aaId,slug]){
  const f=path.join(OUT,aaId+".json"); if(fs.existsSync(f)) return false;   // cached: no request, no wait
  const h=await get(`https://worldathletics.org/athletes/${slug}`);
  if(!h){fs.writeFileSync(f,JSON.stringify({aaId,missing:true}));return;}
  if(h.startsWith("ERR")){fs.appendFileSync(path.join(OUT,"..","profile_errors.csv"),aaId+","+slug+","+h+","+new Date().toISOString()+"\n");return;}
  let p; try{p=nd(h).props.pageProps}catch(e){fs.writeFileSync(f,JSON.stringify({aaId,missing:true}));return;}
  const c=p.competitor||{}, b=c.basicData||{};
  const rec={aaId, givenName:b.givenName, familyName:b.familyName, birthDate:b.birthDate, countryCode:b.countryCode,
    male:b.male, iaafId:b.iaafId, transfersOfAllegiance:b.transfersOfAllegiance,
    activeYears:(c.resultsByYear||{}).activeYears||null,
    activeSeasonsSB:(c.seasonsBests||{}).activeSeasons||null,
    progression:(c.progressionOfSeasonsBests||[]).map(d=>({discipline:d.discipline,indoor:d.indoor,eventId:d.eventId,
       results:d.results.map(r=>({season:r.season,mark:r.mark,num:r.numericResult,wind:r.wind,date:r.date,score:r.resultScore,listPos:r.listPosition,competition:r.competition,venue:r.venue}))})),
    personalBests:((c.personalBests||{}).results||[]).map(r=>({discipline:r.discipline,indoor:r.indoor,mark:r.mark,date:r.date,score:r.resultScore})),
    championships:(((p.championships||{}).results)||[]).flatMap(cat=>(cat.results||[]).map(r=>({category:cat.category,discipline:r.discipline,competition:r.competition,race:r.race,place:r.place,result:r.result,date:r.date,competitionId:r.competitionId,eventId:r.eventId}))),
    honours:(c.honours||[]).flatMap(cat=>(cat.results||[]).map(r=>({category:cat.categoryName,discipline:r.discipline,competition:r.competition,place:r.place,mark:r.mark,date:r.date})))};
  fs.writeFileSync(f,JSON.stringify(rec));
}
(async()=>{
  const CONC=1; let i=0, n=0;
  async function worker(){while(i<list.length){const x=list[i++];const fetched=await one(x);n++;if(n%50==0)console.log(new Date().toISOString(),n,"/",list.length);if(fetched!==false)await sleep(PACE+Math.random()*4000);}}
  await Promise.all(Array.from({length:CONC},worker)); console.log("done",n);
})();
