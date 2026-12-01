// Scrape all round-by-round results for target running events from each championship
const fs=require("fs"),path=require("path");
const UA="Mozilla/5.0 (Windows NT 10.0; Win64; x64) research-scraper";
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const nd=h=>JSON.parse(h.split('__NEXT_DATA__" type="application/json">')[1].split("</script>")[0]);
const OUT="../data/raw/championships"; fs.mkdirSync(OUT,{recursive:true});
const target=/^(Men's|Women's) (100 Metres|200 Metres|400 Metres|800 Metres|1500 Metres|3000 Metres|5000 Metres|10,000 Metres|100 Metres Hurdles|110 Metres Hurdles|400 Metres Hurdles|3000 Metres Steeplechase)$/;
async function get(url){for(let i=0;i<3;i++){try{const r=await fetch(url,{headers:{"user-agent":UA}});if(r.ok)return await r.text();if(r.status==500&&i>=1)return null;}catch(e){} await sleep(2000*(i+1));} return null;}
(async()=>{
 const comps=JSON.parse(fs.readFileSync("../data/raw/competitions.json"));
 for(const c of comps){
   const base=`https://worldathletics.org/competition/calendar-results/results/${c.id}`;
   const p=nd(await get(base)).props.pageProps.calendarEventsResults; await sleep(700);
   const evs=p.options.events.filter(e=>target.test(e.name));
   for(const e of evs){
     const f=path.join(OUT,`${c.year}_${c.type}_${e.id}.json`);
     if(fs.existsSync(f)) continue;
     const hh=await get(`${base}?eventId=${e.id}`); await sleep(700); if(!hh){fs.writeFileSync(f,"null");continue;}
     const q=nd(hh).props.pageProps.calendarEventsResults;
     // keep only the event matching this id (page can include combined events with same name)
     const events=q.eventTitles.flatMap(t=>t.events).filter(x=>x.eventId==e.id);
     fs.writeFileSync(f,JSON.stringify({competition:c,event:e,data:events}));
   }
   console.log(c.year,c.type,evs.length,"events");
 }
})();
