// Find World Athletics competition IDs for World Championships (1983-2025) and Olympic Games (1984-2021)
const fs=require("fs");
const UA="Mozilla/5.0 (Windows NT 10.0; Win64; x64) research-scraper";
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const years={WC:[1983,1987,1991,1993,1995,1997,1999,2001,2003,2005,2007,2009,2011,2013,2015,2017,2019,2022,2023,2025],
             OG:[1984,1988,1992,1996,2000,2004,2008,2012,2016,2021]};
function nd(h){return JSON.parse(h.split('__NEXT_DATA__" type="application/json">')[1].split("</script>")[0]);}
(async()=>{
 const out=[];
 for(const [type,ys] of Object.entries(years)) for(const y of ys){
   let found=null;
   for(const [s,e] of [[`${y}-07-01`,`${y}-08-31`],[`${y}-09-01`,`${y}-10-31`]]){
     for(let page=0;page<6 && !found;page++){
       const url=`https://worldathletics.org/competition/calendar-results?startDate=${s}&endDate=${e}&offset=${page*50}`;
       const r=await fetch(url,{headers:{"user-agent":UA}}); const h=await r.text(); await sleep(800);
       let res; try{res=nd(h).props.pageProps.initialEvents.results||[]}catch(err){break}
       for(const c of res){
         const n=c.name;
         const ok = type==="WC" ? /World (Athletics )?Championships/i.test(n) && !/U ?20|U ?18|Junior|Youth|Indoor|Masters|Relays|Cross|Race Walk|Half|Road|Team|Para|Universi|Military/i.test(n)
                                : /Olymp/i.test(n) && !/Youth|Para|Junior/i.test(n);
         if(ok && c.hasResults){found={type,year:y,id:c.id,name:n,startDate:c.startDate,endDate:c.endDate,venue:c.venue};break;}
       }
       if(res.length<50) break;
     }
     if(found) break;
   }
   console.log(type,y,found?found.id+" "+found.name+" "+found.startDate:"NOT FOUND");
   if(found) out.push(found);
 }
 fs.writeFileSync("../data/raw/competitions.json",JSON.stringify(out,null,1));
})();
